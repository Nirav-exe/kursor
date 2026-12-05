import AppKit
import Foundation
import KursorCore
import SwiftUI

struct DeviceStatus: Identifiable, Equatable {
    let id: DeviceKind
    var name: String
    var connected: Bool
    var detail: String
}

@MainActor
final class AppModel: ObservableObject {
    @Published var profiles: [Profile] = []
    @Published var activeProfileID: UUID?
    @Published var devices: [DeviceStatus] = [
        DeviceStatus(id: .keyboard, name: "EvoFox Ronin", connected: false, detail: "Not found"),
        DeviceStatus(id: .mouse, name: "Logitech G502", connected: false, detail: "Not found"),
    ]
    @Published var lastMessage: String?

    private let store = ProfileStore()
    private var mouse: G502Driver?
    private var keyboard: EvoFoxRoninDriver?
    private let hardware = DispatchQueue(label: "kursor.hardware")
    private var tracker = ConnectionTracker()
    private var watchTimer: Timer?

    init() {
        do {
            let contents = try store.load()
            profiles = contents.profiles
            activeProfileID = contents.activeProfileID ?? contents.profiles.first?.id
        } catch {
            profiles = Profile.defaults
            activeProfileID = profiles.first?.id
            lastMessage = "Could not read saved profiles, using defaults: \(error.localizedDescription)"
        }
        refreshDevices()
        watchForPlugAndUnplug()
    }

    var activeProfile: Profile? {
        profiles.first { $0.id == activeProfileID }
    }

    // MARK: Profiles

    func activate(_ profile: Profile) {
        activeProfileID = profile.id
        save()
        apply(profile)
    }

    func update(_ profile: Profile) {
        guard let index = profiles.firstIndex(where: { $0.id == profile.id }) else { return }
        profiles[index] = profile
        save()
        if profile.id == activeProfileID { apply(profile) }
    }

    func addProfile() {
        let profile = Profile(name: "New profile")
        profiles.append(profile)
        save()
    }

    func delete(_ profile: Profile) {
        profiles.removeAll { $0.id == profile.id }
        if activeProfileID == profile.id { activeProfileID = profiles.first?.id }
        save()
    }

    private func save() {
        do {
            try store.save(.init(profiles: profiles, activeProfileID: activeProfileID))
        } catch {
            lastMessage = "Could not save profiles: \(error.localizedDescription)"
        }
    }

    // MARK: Devices

    func refreshDevices() {
        hardware.async { [weak self] in
            let mouse = try? G502Driver.connect()
            let keyboard = try? EvoFoxRoninDriver.connect()
            let dpi = try? mouse?.currentDPI()
            Task { @MainActor in
                guard let self else { return }
                self.mouse = mouse
                self.keyboard = keyboard
                self.setStatus(.mouse, name: mouse?.displayName ?? "Logitech G502", connected: mouse != nil,
                               detail: mouse == nil ? "Not found" : "Connected, \(dpi.map { "\($0) DPI" } ?? "DPI unknown")")
                self.setStatus(.keyboard, name: "EvoFox Ronin", connected: keyboard != nil,
                               detail: keyboard == nil ? "Not found" : "Connected")

                var now: Set<DeviceKind> = []
                if mouse != nil { now.insert(.mouse) }
                if keyboard != nil { now.insert(.keyboard) }
                let appeared = self.tracker.update(now)
                if !appeared.isEmpty, let profile = self.activeProfile {
                    self.apply(profile, to: appeared)
                }
            }
        }
    }

    /// Every 3 s, lists (without opening) the devices that are plugged in, and rescans
    /// only when that differs from what the menu shows.
    private func watchForPlugAndUnplug() {
        watchTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkPresence() }
        }
    }

    private func checkPresence() {
        let shown = tracker.connected
        hardware.async { [weak self] in
            var present: Set<DeviceKind> = []
            if DeviceFinder.g502() != nil { present.insert(.mouse) }
            if EvoFoxRoninDriver.findDevice() != nil { present.insert(.keyboard) }
            guard present != shown else { return }
            Task { @MainActor in self?.refreshDevices() }
        }
    }

    private func setStatus(_ kind: DeviceKind, name: String, connected: Bool, detail: String) {
        guard let index = devices.firstIndex(where: { $0.id == kind }) else { return }
        devices[index] = DeviceStatus(id: kind, name: name, connected: connected, detail: detail)
    }

    private func apply(_ profile: Profile, to kinds: Set<DeviceKind> = [.mouse, .keyboard]) {
        var drivers: [DeviceDriver] = []
        if let mouse, kinds.contains(.mouse) { drivers.append(mouse) }
        if let keyboard, kinds.contains(.keyboard) { drivers.append(keyboard) }
        let targets = drivers
        guard !targets.isEmpty else {
            lastMessage = "Switched to \(profile.name). No devices connected yet."
            return
        }
        hardware.async { [weak self] in
            var problems: [String] = []
            for driver in targets {
                do { try driver.apply(profile) } catch { problems.append("\(driver.displayName): \(error)") }
            }
            Task { @MainActor in
                self?.lastMessage = problems.isEmpty
                    ? "Switched to \(profile.name)."
                    : problems.joined(separator: "\n")
                self?.refreshDevices()
            }
        }
    }
}
