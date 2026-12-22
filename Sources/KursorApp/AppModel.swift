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
    /// A model Kursor supports but hasn't been tried on real hardware yet.
    var untested = false
    /// What the drivers learnt while connecting; filled in by refreshDevices, never per redraw.
    var info: DeviceInfo?
}

/// The facts the Devices page shows about a connected device.
struct DeviceInfo: Equatable {
    enum Connection: String { case usb = "USB", receiver = "Receiver", bluetooth = "Bluetooth" }

    var protocolName: String
    var vendorID: Int
    var productID: Int
    var connection: Connection
    /// The mouse's DPI range, from the sensor itself.
    var dpiRange: ClosedRange<Int>?
    var currentDPI: Int?
    /// Light zones (mouse) or lamps (Dynamic Lighting); nil when not known.
    var lightZones: Int?
    /// Lighting written to the device's own memory, kept after unplugging.
    var savesToMemory = false

    var usbID: String { String(format: "%04X:%04X", vendorID, productID) }

    static func connection(transport: String, viaReceiver: Bool = false) -> Connection {
        if viaReceiver { return .receiver }
        return transport.localizedCaseInsensitiveContains("bluetooth") ? .bluetooth : .usb
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var profiles: [Profile] = []
    @Published var activeProfileID: UUID?
    @Published var devices: [DeviceStatus] = [
        DeviceStatus(id: .keyboard, name: "Evision keyboard", connected: false, detail: "Not found"),
        DeviceStatus(id: .mouse, name: "Logitech mouse", connected: false, detail: "Not found"),
    ]
    @Published var lastMessage: String?
    /// Switch profiles when an app listed in a profile comes to the front. Saved between launches.
    @Published var autoSwitchEnabled: Bool = UserDefaults.standard.object(forKey: "autoSwitchEnabled") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(autoSwitchEnabled, forKey: "autoSwitchEnabled")
            guard autoSwitchEnabled, !oldValue else { return }
            autoSwitch(to: autoSwitcher.turnedOn(frontmost: NSWorkspace.shared.frontmostApplication?.bundleIdentifier,
                                                 in: profiles, activeID: activeProfileID))
        }
    }
    /// What the mouse's sensor accepts; the G502 HERO's range until the mouse has been read.
    @Published var dpiCapability: DPICapability = .g502Hero
    /// When an edit was last autosaved, for the dashboard's "Saved" indicator.
    @Published var lastSaved: Date?
    /// When the devices were last scanned, and whether Input Monitoring was on then.
    @Published var lastScan: Date?
    @Published var inputMonitoringOn = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted

    /// Sound-reactive lighting, running while the active profile uses a sound style.
    let sound = SoundController()
    /// True while the mouse lights follow the sound frame by frame.
    private var mouseFollowsSound = false
    private var mouseLiveBusy = false
    private var mouseLastSent = Date.distantPast
    private var mouseLastColor: KursorCore.RGBColor?
    /// Live per-key colour on the keyboard (RAM only), while a sound style is active.
    private var keyboardFollowsSound = false
    private var keyVisualizer: KeyboardVisualizer?
    private var keysBusy = false
    private var keysLastSent = Date.distantPast
    private var keysKeepAlive: Timer?
    /// Live colours have their own queue so the mouse and keyboard streams do not wait on each other.
    private let liveKeys = DispatchQueue(label: "kursor.live-keys")

    private let store = ProfileStore()
    private var mouse: G502Driver?
    private var keyboard: EvoFoxRoninDriver?
    /// Dynamic Lighting devices stand in when no Logitech mouse or Evision keyboard is connected.
    private var lampKeyboard: LampArrayDriver?
    private var lampMouse: LampArrayDriver?
    private var lampVisualizer: KeyboardVisualizer?
    private var lampLayout: [Int: (column: Int, row: Int)] = [:]
    private var lampBusy = false
    private var lampLastSent = Date.distantPast
    private var lampCount = 0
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
            lastMessage = "Could not read saved profiles, so Kursor is using the defaults. \(error.localizedDescription)"
        }
        refreshDevices()
        watchForPlugAndUnplug()
        watchFrontApp()
        sound.onFrame = { [weak self] levels, color in
            self?.showLiveMouseColor(color)
            self?.showLiveKeys(levels)
        }
        syncSound()
    }

    private var isShutDown = false

    /// Stops everything Kursor runs so the process can exit cleanly: the audio tap, keyboard
    /// live mode, Dynamic Lighting control, every timer and observer, the device watcher and
    /// the HID connections. Waits briefly for queued device writes. Safe to call twice.
    /// Kursor has no login item, launch agent or helper, so after this nothing keeps running.
    func shutdown() {
        guard !isShutDown else { return }
        isShutDown = true

        sound.configure(style: nil, brightness: 1)   // stops the tap and its aggregate device
        mouseFollowsSound = false
        stopLiveKeys()                               // ends keyboard live mode (endDirect)
        keysKeepAlive?.invalidate(); keysKeepAlive = nil
        backupTimer?.invalidate(); backupTimer = nil
        deviceWatcher = nil
        if let appObserver { NSWorkspace.shared.notificationCenter.removeObserver(appObserver) }
        appObserver = nil

        let mouse = mouse, keyboard = keyboard
        let lamps = [lampKeyboard, lampMouse].compactMap { $0 }
        self.mouse = nil; self.keyboard = nil; lampKeyboard = nil; lampMouse = nil
        lampVisualizer = nil; keyVisualizer = nil

        // Let queued writes finish (bounded, so a stuck device cannot hold up quitting), then
        // hand Dynamic Lighting back to the devices and close every HID connection.
        let drained = DispatchGroup()
        for queue in [liveKeys, hardware] {
            drained.enter()
            queue.async { drained.leave() }
        }
        _ = drained.wait(timeout: .now() + 1.5)
        lamps.forEach { $0.close() }
        mouse?.channel.device.close()
        keyboard?.device.close()
    }

    /// The power button: shuts down, then exits (the menu bar icon goes with the process).
    func quit() {
        shutdown()
        NSApp.terminate(nil)
    }

    var activeProfile: Profile? {
        profiles.first { $0.id == activeProfileID }
    }

    // MARK: Profiles

    /// Switches to a profile picked by hand.
    func activate(_ profile: Profile) {
        autoSwitcher.pickedByHand()
        makeActive(profile)
    }

    private func makeActive(_ profile: Profile) {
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
            startLiveKeys(style: style, brightness: profile.keyboard.brightness)
        } else {
            sound.configure(style: nil, brightness: 1)
            mouseFollowsSound = false
            stopLiveKeys()
        }
    }

    /// Puts the keyboard in live mode: Kursor sets each key's colour per frame, in RAM only.
    private func startLiveKeys(style: SoundStyle, brightness: Double) {
        keyboardFollowsSound = true
        lampVisualizer?.style = style
        lampVisualizer?.brightness = brightness
        if keyVisualizer != nil {
            keyVisualizer?.style = style
            keyVisualizer?.brightness = brightness
            return
        }
        guard let keyboard else { return }
        liveKeys.async { [weak self] in
            let size = (try? keyboard.colorMapSize()) ?? 0
            Task { @MainActor in
                guard let self, self.keyboardFollowsSound, size > 0 else { return }
                self.keyVisualizer = KeyboardVisualizer(mapSize: size, style: style, brightness: brightness)
            }
        }
        // The keyboard leaves live mode about a second after the last update; during quiet
        // passages (no new frames) keep it there.
        keysKeepAlive?.invalidate()
        keysKeepAlive = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.keepLiveKeysAlive() }
        }
    }

    private func stopLiveKeys() {
        guard keyboardFollowsSound else { return }
        keyboardFollowsSound = false
        keyVisualizer = nil
        lampVisualizer = nil
        keysKeepAlive?.invalidate()
        keysKeepAlive = nil
        if let keyboard { liveKeys.async { try? keyboard.endDirect() } }
    }

    private func showLiveKeys(_ levels: SoundLevels) {
        if keyboard == nil, let lampKeyboard { return showLiveLamps(levels, on: lampKeyboard) }
        guard keyboardFollowsSound, let keyboard, var visualizer = keyVisualizer else { return }
        let colors = visualizer.frame(levels)   // advance falling notes even when a frame is skipped
        keyVisualizer = visualizer
        // 25 frames a second looks smooth on keys and halves the USB traffic of sending every frame.
        let now = Date()
        guard !keysBusy, now.timeIntervalSince(keysLastSent) >= 1.0 / 25 else { return }
        keysBusy = true
        keysLastSent = now
        let size = visualizer.mapSize
        liveKeys.async { [weak self] in
            try? keyboard.showDirect(colors, mapSize: size)
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.keysBusy = false } }
        }
    }

    private func keepLiveKeysAlive() {
        guard keyboardFollowsSound, !keysBusy, let keyboard, keyVisualizer != nil,
              Date().timeIntervalSince(keysLastSent) > 0.25 else { return }
        if keyVisualizer?.style == .spectrum || keyVisualizer?.style == .ripple {
            showLiveKeys(.silent)   // lets notes and ripples finish falling
        } else {
            keysLastSent = Date()
            liveKeys.async { try? keyboard.keepDirectAlive() }
        }
    }

    /// The keyboard visualiser on a Dynamic Lighting device: 16 columns spread over its lamps
    /// by position, at no more than the device's own update rate.
    private func showLiveLamps(_ levels: SoundLevels, on lamps: LampArrayDriver) {
        guard keyboardFollowsSound, let profile = activeProfile,
              case .soundReactive(let style) = profile.keyboard.lighting else { return }
        if lampVisualizer == nil {
            let columns = 16
            lampVisualizer = KeyboardVisualizer(mapSize: columns * EvisionProtocol.rowsPerColumn, style: style,
                                                brightness: profile.keyboard.brightness)
            lampLayout = lamps.grid(columns: columns, rows: KeyboardVisualizer.rows)
        }
        guard var visualizer = lampVisualizer else { return }
        let colors = visualizer.frame(levels)
        lampVisualizer = visualizer
        let now = Date()
        guard !lampBusy, now.timeIntervalSince(lampLastSent) >= lamps.frameInterval else { return }
        lampBusy = true
        lampLastSent = now
        let layout = lampLayout
        liveKeys.async { [weak self] in
            try? lamps.show { lamp in
                guard let spot = layout[lamp.id] else { return KursorCore.RGBColor(red: 0, green: 0, blue: 0) }
                let index = EvisionProtocol.ledIndex(column: spot.column, row: spot.row)
                return colors.indices.contains(index) ? colors[index] : KursorCore.RGBColor(red: 0, green: 0, blue: 0)
            }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.lampBusy = false } }
        }
    }

    /// Sends one frame of colour to the mouse, skipping frames while the last is still being sent.
    private func showLiveMouseColor(_ color: KursorCore.RGBColor) {
        let now = Date()
        let native = mouse
        let lamps = native == nil ? lampMouse : nil
        guard mouseFollowsSound, !mouseLiveBusy, native != nil || lamps != nil,
              now.timeIntervalSince(mouseLastSent) >= max(1.0 / 20, lamps?.frameInterval ?? 0),
              color != mouseLastColor else { return }
        mouseLiveBusy = true
        mouseLastSent = now
        mouseLastColor = color
        hardware.async { [weak self] in
            if let native { try? native.showLive(color) } else { try? lamps?.showSolid(color) }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.mouseLiveBusy = false } }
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
    private var autoSwitcher = AutoSwitcher(ownBundleID: Bundle.main.bundleIdentifier)

    /// The switching rules are in `AutoSwitcher`.
    private func watchFrontApp() {
        appObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let bundleID = app?.bundleIdentifier
            let isRegularApp = app?.activationPolicy == .regular
            Task { @MainActor in self?.frontAppChanged(to: bundleID, isRegularApp: isRegularApp) }
        }
    }

    private func frontAppChanged(to bundleID: String?, isRegularApp: Bool) {
        autoSwitch(to: autoSwitcher.appActivated(bundleID, isRegularApp: isRegularApp, enabled: autoSwitchEnabled,
                                                 in: profiles, activeID: activeProfileID), app: bundleID)
    }

    private func autoSwitch(to profile: Profile?, app: String? = nil) {
        guard let profile else { return }
        makeActive(profile)
        lastMessage = "Switched to \(profile.name) for \(app ?? "the app in front")."
    }

    // MARK: Devices

    func refreshDevices() {
        let openLamps = [lampKeyboard, lampMouse].compactMap { $0 }
        hardware.async { [weak self] in
            var mouseError: Error?
            var keyboardError: Error?
            let mouse: G502Driver?
            let keyboard: EvoFoxRoninDriver?
            do { mouse = try G502Driver.connect() } catch { mouse = nil; mouseError = error }
            do { keyboard = try EvoFoxRoninDriver.connect() } catch { keyboard = nil; keyboardError = error }
            let dpi = try? mouse?.currentDPI()
            let capability = try? mouse?.dpiCapability()
            let mouseZones = mouse.flatMap { $0.supportsLighting() ? (try? $0.lightingZones().count) : 0 }
            let lamps = LampArrayDriver.connect(keeping: openLamps, needKeyboard: keyboard == nil, needMouse: mouse == nil)
            let lampCount = LampArrayDriver.findAll().count
            let monitoring = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
            Task { @MainActor in
                guard let self else { return }
                self.lastScan = Date()
                if self.inputMonitoringOn != monitoring { self.inputMonitoringOn = monitoring }
                self.mouse = mouse
                if self.lampKeyboard !== lamps.keyboard { self.lampVisualizer = nil }
                self.lampKeyboard = lamps.keyboard
                self.lampMouse = lamps.mouse
                self.lampCount = lampCount
                let keyboardChanged = self.keyboard !== keyboard
                self.keyboard = keyboard
                if keyboardChanged, self.keyboardFollowsSound {
                    // A newly opened keyboard needs live mode set up again.
                    self.keyVisualizer = nil
                    self.syncSound()
                }
                if let capability, capability != self.dpiCapability { self.dpiCapability = capability }
                if let mouse {
                    let device = mouse.channel.device
                    let range = capability.map { $0.minimum...$0.maximum }
                    self.setStatus(.mouse, name: mouse.displayName, connected: true,
                                   detail: "Connected, \(dpi.map { "\($0) DPI" } ?? "DPI unknown")",
                                   untested: !mouse.isConfirmed,
                                   info: DeviceInfo(protocolName: "Logitech HID++ 2.0", vendorID: device.vendorID,
                                                    productID: device.productID,
                                                    connection: DeviceInfo.connection(transport: device.transport,
                                                                                      viaReceiver: mouse.channel.deviceIndex != 0xFF),
                                                    dpiRange: range, currentDPI: dpi, lightZones: mouseZones))
                } else if let lampMouse = lamps.mouse {
                    self.setStatus(.mouse, name: lampMouse.displayName, connected: true,
                                   detail: "Connected, Dynamic Lighting", untested: true,
                                   info: Self.lampInfo(lampMouse))
                } else {
                    self.setStatus(.mouse, name: "Logitech mouse", connected: false,
                                   detail: Self.notConnectedDetail(mouseError))
                }
                if let keyboard {
                    self.setStatus(.keyboard, name: keyboard.displayName, connected: true, detail: "Connected",
                                   untested: !keyboard.isConfirmed,
                                   info: DeviceInfo(protocolName: "Evision", vendorID: keyboard.device.vendorID,
                                                    productID: keyboard.device.productID,
                                                    connection: DeviceInfo.connection(transport: keyboard.device.transport),
                                                    savesToMemory: true))
                } else if let lampKeyboard = lamps.keyboard {
                    self.setStatus(.keyboard, name: lampKeyboard.displayName, connected: true,
                                   detail: "Connected, Dynamic Lighting", untested: true,
                                   info: Self.lampInfo(lampKeyboard))
                } else {
                    self.setStatus(.keyboard, name: "Evision keyboard", connected: false,
                                   detail: Self.notConnectedDetail(keyboardError))
                }
                if [mouseError, keyboardError].contains(where: Self.isBlockedByInputMonitoring) {
                    self.askForInputMonitoring()
                }

                var now: Set<DeviceKind> = []
                if mouse != nil || lamps.mouse != nil { now.insert(.mouse) }
                if keyboard != nil || lamps.keyboard != nil { now.insert(.keyboard) }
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
        let lampsShown = lampCount
        hardware.async { [weak self] in
            var present: Set<DeviceKind> = []
            if DeviceFinder.logitechMouse() != nil { present.insert(.mouse) }
            if EvoFoxRoninDriver.findDevice() != nil { present.insert(.keyboard) }
            // Dynamic Lighting devices come from any brand; a change in their number means a rescan.
            guard present != shown || LampArrayDriver.findAll().count != lampsShown else { return }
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

    private func setStatus(_ kind: DeviceKind, name: String, connected: Bool, detail: String, untested: Bool = false,
                           info: DeviceInfo? = nil) {
        guard let index = devices.firstIndex(where: { $0.id == kind }) else { return }
        let status = DeviceStatus(id: kind, name: name, connected: connected, detail: detail,
                                  untested: connected && untested, info: connected ? info : nil)
        // Only publish real changes, so an unchanged scan doesn't redraw every window.
        if devices[index] != status { devices[index] = status }
    }

    /// Shows the mouse's DPI after a profile switch, without opening the devices again.
    private func showCurrentDPI(_ dpi: Int) {
        guard let index = devices.firstIndex(where: { $0.id == .mouse }), devices[index].connected,
              var info = devices[index].info, info.currentDPI != dpi else { return }
        info.currentDPI = dpi
        var status = devices[index]
        status.info = info
        status.detail = "Connected, \(dpi) DPI"
        devices[index] = status
    }

    private static func lampInfo(_ lamp: LampArrayDriver) -> DeviceInfo {
        DeviceInfo(protocolName: "Dynamic Lighting", vendorID: lamp.device.vendorID, productID: lamp.device.productID,
                   connection: DeviceInfo.connection(transport: lamp.device.transport), lightZones: lamp.lamps.count)
    }

    private func apply(_ profile: Profile, to kinds: Set<DeviceKind> = [.mouse, .keyboard]) {
        var drivers: [DeviceDriver] = []
        // A Dynamic Lighting device stands in only when the native driver isn't connected.
        var mouseDriver: DeviceDriver? = lampMouse
        if let mouse { mouseDriver = mouse }
        var keyboardDriver: DeviceDriver? = lampKeyboard
        if let keyboard { keyboardDriver = keyboard }
        if kinds.contains(.mouse), let mouseDriver { drivers.append(mouseDriver) }
        if kinds.contains(.keyboard), let keyboardDriver { drivers.append(keyboardDriver) }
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
            // Read the new DPI from the mouse that is already open, for the Devices page.
            let dpi = mouseChanged && problems.isEmpty
                ? drivers.lazy.compactMap { $0 as? G502Driver }.first.flatMap { try? $0.currentDPI() }
                : nil
            Task { @MainActor in
                self.lastMessage = problems.isEmpty
                    ? "Switched to \(profile.name)."
                    : problems.joined(separator: "\n")
                if let dpi { self.showCurrentDPI(dpi) }
                // A failed write may mean a device went away: only then scan everything again.
                if !problems.isEmpty { self.refreshDevices() }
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
