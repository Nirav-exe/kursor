import AppKit
import Foundation
import IOKit.hid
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
    /// Switch profiles when an app listed in a profile comes to the front. Saved between launches.
    @Published var autoSwitchEnabled: Bool = UserDefaults.standard.object(forKey: "autoSwitchEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(autoSwitchEnabled, forKey: "autoSwitchEnabled") }
    }
    /// What the mouse's sensor accepts; the G502 HERO's range until the mouse has been read.
    @Published var dpiCapability: DPICapability = .g502Hero
    /// When an edit was last autosaved, for the dashboard's "Saved" indicator.
    @Published var lastSaved: Date?

    /// Sound-reactive lighting, running while the active profile uses a sound style.
    let sound = SoundController()
    /// True while the mouse lights follow the sound frame by frame.
    private var mouseFollowsSound = false
    private var mouseLiveBusy = false

    private let store = ProfileStore()
    private var mouse: G502Driver?
    private var keyboard: EvoFoxRoninDriver?
    private let hardware = DispatchQueue(label: "kursor.hardware")
    private var tracker = ConnectionTracker()
    /// The keyboard writes its lighting to its own memory, so keep writes a second apart.
    private var keyboardThrottle = WriteThrottle(minimumInterval: 1.0)
    private var keyboardGeneration = 0
    private var deviceWatcher: DeviceWatcher?
    private var backupTimer: Timer?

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
        watchFrontApp()
        sound.onColor = { [weak self] color in self?.showLiveMouseColor(color) }
        syncSound()
    }

    var activeProfile: Profile? {
        profiles.first { $0.id == activeProfileID }
    }

    // MARK: Profiles

    func activate(_ profile: Profile) {
        activeProfileID = profile.id
        save()
        syncSound()
        apply(profile)
    }

    /// Saves an edited profile. If it is the active one, sends only the parts that changed.
    func update(_ profile: Profile) {
        guard let index = profiles.firstIndex(where: { $0.id == profile.id }) else { return }
        let old = profiles[index]
        guard old != profile else { return }
        profiles[index] = profile
        save()
        lastSaved = Date()
        guard profile.id == activeProfileID else { return }
        syncSound()
        var changed: Set<DeviceKind> = []
        if old.keyboard != profile.keyboard { changed.insert(.keyboard) }
        if old.mouse != profile.mouse
            || (old.keyboard != profile.keyboard && profile.mouse.lighting == .matchKeyboard) {
            changed.insert(.mouse)
        }
        if !changed.isEmpty { apply(profile, to: changed) }
    }

    // MARK: Sound-reactive lighting

    /// Listens to the Mac's audio only while the active profile's keyboard uses a sound style.
    /// The keyboard runs its own spectrum effect (it cannot take live colours yet); a mouse set
    /// to "Match keyboard" follows the music live.
    private func syncSound() {
        if let profile = activeProfile, case .soundReactive(let style) = profile.keyboard.lighting {
            sound.configure(style: style, brightness: profile.keyboard.brightness)
            mouseFollowsSound = profile.mouse.lighting == .matchKeyboard
        } else {
            sound.configure(style: nil, brightness: 1)
            mouseFollowsSound = false
        }
    }

    /// Sends one frame of colour to the mouse, skipping frames while the last is still being sent.
    private func showLiveMouseColor(_ color: KursorCore.RGBColor) {
        guard mouseFollowsSound, !mouseLiveBusy, let mouse else { return }
        mouseLiveBusy = true
        hardware.async { [weak self] in
            try? mouse.showLive(color)
            Task { @MainActor in self?.mouseLiveBusy = false }
        }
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
        syncSound()
    }

    private func save() {
        do {
            try store.save(.init(profiles: profiles, activeProfileID: activeProfileID))
        } catch {
            lastMessage = "Could not save profiles: \(error.localizedDescription)"
        }
    }

    // MARK: Auto-switch

    private var appObserver: NSObjectProtocol?

    /// A manual switch (menu bar or sidebar) holds until the next time another app comes
    /// to the front, because auto-switch only acts on that event.
    private func watchFrontApp() {
        appObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let bundleID = app?.bundleIdentifier
            Task { @MainActor in self?.frontAppChanged(to: bundleID) }
        }
    }

    private func frontAppChanged(to bundleID: String?) {
        guard autoSwitchEnabled, bundleID != Bundle.main.bundleIdentifier,
              let profile = AutoSwitch.profile(forApp: bundleID, in: profiles, activeID: activeProfileID)
        else { return }
        activate(profile)
        lastMessage = "Switched to \(profile.name) for \(bundleID ?? "this app")."
    }

    // MARK: Devices

    func refreshDevices() {
        hardware.async { [weak self] in
            var mouseError: Error?
            var keyboardError: Error?
            let mouse: G502Driver?
            let keyboard: EvoFoxRoninDriver?
            do { mouse = try G502Driver.connect() } catch { mouse = nil; mouseError = error }
            do { keyboard = try EvoFoxRoninDriver.connect() } catch { keyboard = nil; keyboardError = error }
            let dpi = try? mouse?.currentDPI()
            let capability = try? mouse?.dpiCapability()
            Task { @MainActor in
                guard let self else { return }
                self.mouse = mouse
                self.keyboard = keyboard
                if let capability { self.dpiCapability = capability }
                self.setStatus(.mouse, name: mouse?.displayName ?? "Logitech G502", connected: mouse != nil,
                               detail: mouse != nil ? "Connected, \(dpi.map { "\($0) DPI" } ?? "DPI unknown")"
                                   : Self.notConnectedDetail(mouseError))
                self.setStatus(.keyboard, name: "EvoFox Ronin", connected: keyboard != nil,
                               detail: keyboard != nil ? "Connected" : Self.notConnectedDetail(keyboardError))
                if [mouseError, keyboardError].contains(where: Self.isBlockedByInputMonitoring) {
                    self.askForInputMonitoring()
                }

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

    /// macOS tells Kursor when a Logitech or EvoFox device is plugged in or removed (no polling).
    /// Kursor then lists (without opening) what is plugged in and rescans only if that changed.
    private func watchForPlugAndUnplug() {
        deviceWatcher = DeviceWatcher(vendorIDs: [KnownDevices.logitechVendorID, KnownDevices.evofoxRonin.vendorID]) {
            [weak self] in
            Task { @MainActor in self?.checkPresence() }
        }
        // A slow safety net in case a notification is ever missed.
        backupTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkPresence() }
        }
        backupTimer?.tolerance = 10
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

    /// "Not found" when the device is not plugged in; the open error when it is but cannot be opened
    /// (most often a missing Input Monitoring permission).
    private static func isBlockedByInputMonitoring(_ error: Error?) -> Bool {
        (error as? HIDError)?.isTransientOpenFailure ?? false
    }

    private var askedForInputMonitoring = false

    /// Both devices share their settings channel with their typing/clicking interface, so macOS
    /// asks for Input Monitoring. Ask once per launch; macOS shows its prompt or adds Kursor to
    /// System Settings > Privacy & Security > Input Monitoring.
    private func askForInputMonitoring() {
        guard !askedForInputMonitoring else { return }
        askedForInputMonitoring = true
        if !IOHIDRequestAccess(kIOHIDRequestTypeListenEvent) {
            lastMessage = "Turn on Kursor in System Settings > Privacy & Security > Input Monitoring, then press Scan again."
        }
    }

    private static func notConnectedDetail(_ error: Error?) -> String {
        guard let error else { return "Not found" }
        if isBlockedByInputMonitoring(error) {
            return "Needs Input Monitoring"
        }
        return "Could not open: \(error)"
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
        // The keyboard waits for its next free slot; if a newer edit arrives meanwhile,
        // only the newest one is written.
        var keyboardDelay: TimeInterval = 0
        if targets.contains(where: { $0.kind == .keyboard }) {
            keyboardDelay = keyboardThrottle.reserve(now: Date())
            keyboardGeneration += 1
        }
        let generation = keyboardGeneration
        let mouseChanged = targets.contains { $0.kind == .mouse }

        @Sendable nonisolated func run(_ drivers: [DeviceDriver]) {
            var problems: [String] = []
            for driver in drivers {
                do { try driver.apply(profile) } catch { problems.append("\(driver.displayName): \(error)") }
            }
            Task { @MainActor in
                self.lastMessage = problems.isEmpty
                    ? "Switched to \(profile.name)."
                    : problems.joined(separator: "\n")
                if mouseChanged { self.refreshDevices() }   // updates the DPI shown
            }
        }

        let mice = targets.filter { $0.kind != .keyboard }
        let keyboards = targets.filter { $0.kind == .keyboard }
        if !mice.isEmpty { hardware.async { run(mice) } }
        if !keyboards.isEmpty {
            hardware.asyncAfter(deadline: .now() + keyboardDelay) { [weak self] in
                Task { @MainActor in
                    guard let self, generation == self.keyboardGeneration else { return }
                    self.hardware.async { run(keyboards) }
                }
            }
        }
    }
}
