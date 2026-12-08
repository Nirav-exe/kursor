import AppKit
import KursorCore
import IOKit.hid
import SwiftUI
import UniformTypeIdentifiers

enum SidebarItem: Hashable {
    case profile(UUID)
    case devices
    case privacy
}

/// The full window: profiles on the left, the selected profile's settings on the right.
struct DashboardView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection: SidebarItem?
    /// Bound, so showing and hiding the sidebar is one state change SwiftUI animates itself.
    @State private var columns: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            // The native sidebar, styled like Apple Music's: small icons in the logo's blue, plain
            // labels, the logo blue for the selected row, standard section headers and a quiet badge.
            List(selection: $selection) {
                Section("Profiles") {
                    ForEach(model.profiles) { profile in
                        // .tag must be the outermost modifier, or the List cannot match the row.
                        sidebarLabel(profile.name, symbol: profile.symbol, selected: selection == .profile(profile.id))
                            .badge(profile.id == model.activeProfileID ? Text("Active") : nil)
                            .tag(SidebarItem.profile(profile.id))
                    }
                }
                Section("Kursor") {
                    sidebarLabel("Devices", symbol: "cable.connector", selected: selection == .devices).tag(SidebarItem.devices)
                    sidebarLabel("Privacy", symbol: "lock.shield", selected: selection == .privacy).tag(SidebarItem.privacy)
                }
            }
            .environment(\.sidebarRowSize, .large)
            .tint(Theme.accent)
            // Navy behind the sidebar too, so it belongs with the page instead of a system grey.
            .scrollContentBackground(.hidden)
            .background(Theme.navyLight.opacity(0.85))
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 10) {
                    CoffeeButton()
                    QuitButton()
                    Spacer()
                }
                .padding(12)
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 240, max: 300)
            .toolbar {
                ToolbarItem {
                    Button { model.addProfile() } label: { Label("New Profile", systemImage: "plus") }
                }
            }
        } detail: {
            Group {
            switch selection {
            case .profile(let id):
                if let profile = model.profiles.first(where: { $0.id == id }) {
                    ProfileEditor(profile: profile).id(id)
                }
            case .devices:
                DevicesView()
            case .privacy:
                PrivacyView()
            case nil:
                ContentUnavailableView("Pick a profile", systemImage: "keyboard",
                                       description: Text("Each profile sets your keyboard and mouse together."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlassBackdrop())
            // White text, and a light blue-grey for anything marked secondary.
            .foregroundStyle(Color.white, Theme.textSecondary)
            .toolbarBackground(Theme.navyLight, for: .windowToolbar)
            .navigationSplitViewColumnWidth(min: 560, ideal: 670)
        }
        // Deep blue glass: the dashboard always draws dark, whatever the system setting.
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .onAppear {
            if selection == nil, let id = model.activeProfileID { selection = .profile(id) }
            // In the Dock and Cmd-Tab while the dashboard is open; menu bar only once it closes.
            NSApp.setActivationPolicy(.regular)
            NSApp.activate()
        }
        .onDisappear {
            NSApp.setActivationPolicy(.accessory)
        }
        // Clicking a profile in the sidebar makes it the active one straight away.
        .onChange(of: selection) { _, item in
            guard case .profile(let id) = item, id != model.activeProfileID,
                  let profile = model.profiles.first(where: { $0.id == id }) else { return }
            model.activate(profile)
        }
        // Keep the sidebar in step when a profile is switched from the menu bar.
        .onChange(of: model.activeProfileID) { _, id in
            guard let id, case .profile = selection, selection != .profile(id) else { return }
            selection = .profile(id)
        }
    }

    /// A sidebar label with a small blue icon (white on the selected blue row); the text keeps the
    /// sidebar's own size.
    private func sidebarLabel(_ title: String, symbol: String, selected: Bool) -> some View {
        Label {
            Text(title)
        } icon: {
            // A fixed box: the sidebar scales symbols up to its row size, so a font alone did not
            // make them smaller. Wide symbols (game controller, </>) fit the same 14 pt box.
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .fontWeight(.medium)
                .frame(width: 14, height: 14)
                .foregroundStyle(selected ? Color.white : Theme.logoLight)
        }
    }
}

// MARK: - Profile editor

struct ProfileEditor: View {
    @EnvironmentObject private var model: AppModel
    @State var profile: Profile
    @State private var pendingSave: Task<Void, Never>?
    @State private var confirmingDelete = false

    private enum LightingChoice: String, CaseIterable, Identifiable {
        case off = "Off", solid = "Solid colour", wave = "Wave", sound = "Sound reactive"
        var id: String { rawValue }
    }

    var body: some View {
        ScrollView {
            GlassGroup {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    ProfileHeader(profile: profile)
                    profileCard
                    HStack(alignment: .top, spacing: Theme.gap) {
                        keyboardCard
                        mouseLightingCard
                    }
                    dpiCard
                    autoSwitchCard
                    actions
                }
                .padding(Theme.pagePadding)
            }
        }
        .tint(Theme.accent)
        .navigationTitle(profile.name)
        // Autosave: every change is saved (and, for the active profile, sent to the devices)
        // a moment after the last edit, so dragging a slider does not flood the hardware.
        .onChange(of: profile) { _, edited in
            pendingSave?.cancel()
            pendingSave = Task {
                try? await Task.sleep(for: .milliseconds(600))
                guard !Task.isCancelled else { return }
                model.update(edited)
                pendingSave = nil
            }
        }
        .onDisappear {
            guard let task = pendingSave, !task.isCancelled else { return }
            task.cancel()
            model.update(profile)
        }
    }

    // MARK: Cards

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            CardHeader(title: "Name & icon", symbol: "character.cursor.ibeam")
            TextField("Name", text: $profile.name)
                .textFieldStyle(.roundedBorder)
            Text("Icon")
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 6) {
                ForEach(iconChoices, id: \.self) { symbol in
                    let selected = symbol == profile.symbol
                    Button { profile.symbol = symbol } label: {
                        Image(systemName: symbol).frame(width: 22, height: 22)
                    }
                    .glassButton(prominent: selected)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel(symbol.replacingOccurrences(of: ".", with: " "))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .glassCard()
    }

    private static let icons = [
        "chevron.left.forwardslash.chevron.right", "gamecontroller", "music.note", "headphones",
        "keyboard", "computermouse", "paintbrush", "film", "book", "briefcase", "moon", "flame",
    ]

    /// The built-in icons, plus the profile's own if it uses another one.
    private var iconChoices: [String] {
        Self.icons.contains(profile.symbol) ? Self.icons : [profile.symbol] + Self.icons
    }

    private var keyboardCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                CardHeader(title: "Keyboard", symbol: "keyboard")
                Spacer()
                LightSwatch(fill: keyboardSwatch)
                    .accessibilityLabel("Keyboard lighting preview")
            }
            Picker("Mode", selection: lightingChoice) {
                ForEach(LightingChoice.allCases) { Text($0.rawValue).tag($0) }
            }
            switch profile.keyboard.lighting {
            case .staticColor(let color):
                ColorWheelButton(title: "Colour", color: color) { profile.keyboard.lighting = .staticColor($0) }
            case .wave(let speed):
                Stepper("Speed \(speed)", value: Binding(
                    get: { speed }, set: { profile.keyboard.lighting = .wave(speed: $0) }), in: 1...5)
            case .soundReactive(let style):
                Picker("Style", selection: Binding(
                    get: { style }, set: { profile.keyboard.lighting = .soundReactive($0) })) {
                    ForEach(SoundStyle.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
                SoundMeterView(sound: model.sound, isActiveProfile: profile.id == model.activeProfileID)
                Text("Kursor listens to your Mac's audio output only while this mode is on. Nothing is recorded or saved. Spectrum: bass to treble from left to right, bars rising with the music. Pulse: the whole keyboard brightens with the volume. Ripple: beats send rings of colour outward. A mouse set to Match keyboard follows along. Live colours are never saved to the keyboard.")
                    .font(.caption).foregroundStyle(.secondary)
            default:
                EmptyView()
            }
            LabeledContent("Brightness") {
                Slider(value: $profile.keyboard.brightness, in: 0...1) { Text("Brightness") }
                    .labelsHidden()
            }
        }
        .glassCard()
    }

    private var mouseLightingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                CardHeader(title: "Mouse lighting", symbol: "computermouse")
                Spacer()
                LightSwatch(fill: mouseSwatch)
                    .accessibilityLabel("Mouse lighting preview")
            }
            Picker("Mode", selection: mouseLightingChoice) {
                ForEach(MouseLightingChoice.allCases) { Text($0.rawValue).tag($0) }
            }
            switch profile.mouse.lighting {
            case .staticColor(let color):
                ColorWheelButton(title: "Colour", color: color) { profile.mouse.lighting = .staticColor($0) }
            case .breathing(let color):
                ColorWheelButton(title: "Colour", color: color) { profile.mouse.lighting = .breathing($0) }
            default:
                EmptyView()
            }
            Text("Logo and DPI strip. The number of lit DPI LEDs still shows the DPI level.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .glassCard()
    }

    private var dpiCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Mouse DPI", symbol: "gauge.with.dots.needle.50percent")
            HStack(spacing: 8) {
                ForEach(profile.mouse.dpiLevels.indices, id: \.self) { index in
                    let active = index == profile.mouse.activeDPIIndex
                    Button {
                        profile.mouse.activeDPIIndex = index
                    } label: {
                        VStack(spacing: 2) {
                            Text("\(profile.mouse.dpiLevels[index])")
                                .font(.system(.body, design: .monospaced).weight(.semibold))
                            Text("Level \(index + 1)").font(.system(.caption2, design: .monospaced))
                        }
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .contentShape(Capsule())
                    }
                    .glassButton(prominent: active)
                    .buttonBorderShape(.capsule)
                    .help("Use this level when the profile is active")
                    .accessibilityLabel("Level \(index + 1), \(profile.mouse.dpiLevels[index]) DPI")
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            if profile.mouse.dpiLevels.indices.contains(profile.mouse.activeDPIIndex) {
                Text("Level \(profile.mouse.activeDPIIndex + 1): scroll or tap a preset. Max \(model.dpiCapability.presets.last ?? 25600) DPI.")
                    .font(.caption).foregroundStyle(.secondary)
                DPIScroller(presets: model.dpiCapability.presets,
                            value: $profile.mouse.dpiLevels[profile.mouse.activeDPIIndex])
            }
            HStack {
                Button("Add level") {
                    profile.mouse.dpiLevels.append(model.dpiCapability.newLevel(after: profile.mouse.dpiLevels))
                    profile.mouse.activeDPIIndex = profile.mouse.dpiLevels.count - 1
                }
                Button("Remove last") {
                    guard profile.mouse.dpiLevels.count > 1 else { return }
                    profile.mouse.dpiLevels.removeLast()
                    profile.mouse.activeDPIIndex = min(profile.mouse.activeDPIIndex, profile.mouse.dpiLevels.count - 1)
                }
            }
            .glassButton()
            .buttonBorderShape(.capsule)
        }
        .glassCard()
    }

    private var autoSwitchCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                CardHeader(title: "Auto-switch", symbol: "app.badge.checkmark")
                Spacer()
                Toggle("On", isOn: $model.autoSwitchEnabled).toggleStyle(.switch)
            }
            Text("Kursor switches to this profile when one of these apps comes to the front.")
                .font(.caption).foregroundStyle(.secondary)
            ForEach(profile.autoActivateBundleIDs, id: \.self) { bundleID in
                HStack {
                    AppLabel(bundleID: bundleID)
                    Spacer()
                    Button {
                        profile.autoActivateBundleIDs.removeAll { $0 == bundleID }
                    } label: { Image(systemName: "minus.circle") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(bundleID)")
                }
            }
            let suggestions = recommendedApps
            if !suggestions.isEmpty {
                Text("Recommended for \(profile.name.isEmpty ? "this profile" : profile.name)")
                    .font(.caption).foregroundStyle(.secondary)
                    .padding(.top, 4)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(suggestions, id: \.self) { bundleID in
                            Button { profile.autoActivateBundleIDs.append(bundleID) } label: {
                                HStack(spacing: 4) {
                                    AppLabel(bundleID: bundleID)
                                    Image(systemName: "plus").font(.caption.weight(.bold))
                                }
                                .padding(.horizontal, 4)
                            }
                            .glassButton()
                            .buttonBorderShape(.capsule)
                            .help("Add to auto-switch")
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            HStack {
                Button("Choose an app…") { chooseApp() }
                Menu("Add an open app") {
                    ForEach(Self.openApps(excluding: profile.autoActivateBundleIDs), id: \.bundleID) { app in
                        Button(app.name) { profile.autoActivateBundleIDs.append(app.bundleID) }
                    }
                }
                .fixedSize()
            }
            .glassButton()
            .buttonBorderShape(.capsule)
        }
        .glassCard()
    }

    /// Suggestions that fit this profile and are installed on this Mac (up to 6).
    private var recommendedApps: [String] {
        AppSuggestions.recommended(name: profile.name, symbol: profile.symbol, excluding: profile.autoActivateBundleIDs)
            .filter { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }
            .prefix(6).map { $0 }
    }

    /// Lets you pick any app from the Applications folder.
    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.title = "Choose an app for \(profile.name)"
        panel.prompt = "Add"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            guard let id = Bundle(url: url)?.bundleIdentifier,
                  !profile.autoActivateBundleIDs.contains(where: { $0.caseInsensitiveCompare(id) == .orderedSame })
            else { continue }
            profile.autoActivateBundleIDs.append(id)
        }
    }

    private var actions: some View {
        HStack {
            Button("Delete Profile", role: .destructive) { confirmingDelete = true }
                .glassButton()
                .confirmationDialog("Delete \(profile.name)?", isPresented: $confirmingDelete) {
                    Button("Delete", role: .destructive) {
                        pendingSave?.cancel()
                        model.delete(profile)
                    }
                } message: {
                    Text("This profile and its settings will be removed.")
                }
            Spacer()
            SavedIndicator(pending: pendingSave != nil, lastSaved: model.lastSaved)
        }
        .buttonBorderShape(.capsule)
        .controlSize(.large)
    }

    /// Regular (Dock) apps that are running now, by name.
    static func openApps(excluding: [String]) -> [(name: String, bundleID: String)] {
        let taken = Set(excluding.map { $0.lowercased() })
        let apps: [(name: String, bundleID: String)] = NSWorkspace.shared.runningApplications.compactMap { app in
            guard app.activationPolicy == .regular, let id = app.bundleIdentifier,
                  id != Bundle.main.bundleIdentifier, !taken.contains(id.lowercased()) else { return nil }
            return (name: app.localizedName ?? id, bundleID: id)
        }
        return apps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var keyboardSwatch: AnyShapeStyle { profile.keyboardSwatch }
    private var mouseSwatch: AnyShapeStyle { profile.mouseSwatch }

    private enum MouseLightingChoice: String, CaseIterable, Identifiable {
        case match = "Match keyboard", off = "Off", solid = "Solid colour", breathing = "Breathing", cycle = "Colour cycle"
        var id: String { rawValue }
    }

    private var mouseLightingChoice: Binding<MouseLightingChoice> {
        Binding {
            switch profile.mouse.lighting {
            case .matchKeyboard: return .match
            case .off: return .off
            case .staticColor: return .solid
            case .breathing: return .breathing
            case .colorCycle: return .cycle
            }
        } set: { choice in
            switch choice {
            case .match: profile.mouse.lighting = .matchKeyboard
            case .off: profile.mouse.lighting = .off
            case .solid: profile.mouse.lighting = .staticColor(.white)
            case .breathing: profile.mouse.lighting = .breathing(.cyan)
            case .cycle: profile.mouse.lighting = .colorCycle
            }
        }
    }

    private var lightingChoice: Binding<LightingChoice> {
        Binding {
            switch profile.keyboard.lighting {
            case .off: return .off
            case .staticColor, .onboardEffect: return .solid
            case .wave: return .wave
            case .soundReactive: return .sound
            }
        } set: { choice in
            switch choice {
            case .off: profile.keyboard.lighting = .off
            case .solid: profile.keyboard.lighting = .staticColor(.white)
            case .wave: profile.keyboard.lighting = .wave(speed: 3)
            case .sound: profile.keyboard.lighting = .soundReactive(.spectrum)
            }
        }
    }
}

// MARK: - Devices and privacy

/// The top of every profile page: its icon and name, whether it is active, and a live
/// readout of the devices and the mouse's DPI.
struct ProfileHeader: View {
    @EnvironmentObject private var model: AppModel
    let profile: Profile

    private var isActive: Bool { profile.id == model.activeProfileID }

    var body: some View {
        HStack(spacing: 14) {
            IconTile(symbol: profile.symbol, size: 34, glyph: 15)
            VStack(alignment: .leading, spacing: 3) {
                HUDLabel("Profile", prominent: false)
                HStack(spacing: 10) {
                    Text(profile.name.isEmpty ? "Untitled" : profile.name)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .lineLimit(1)
                    if isActive { ActivePill() }
                }
            }
            Spacer(minLength: 12)
            HStack(spacing: 16) {
                ForEach(model.devices) { device in
                    HStack(spacing: 6) {
                        StatusLight(on: device.connected)
                        Image(systemName: device.id == .keyboard ? "keyboard" : "computermouse")
                            .font(.system(size: 13))
                            .foregroundStyle(device.connected ? .primary : .secondary)
                        if device.untested { UntestedTag() }
                    }
                    .help("\(device.name): \(device.detail)")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(device.name), \(device.connected ? "connected" : "not connected")")
                }
                readout
                Button { model.refreshDevices() } label: {
                    Image(systemName: "arrow.clockwise").frame(width: 18, height: 18)
                }
                .glassButton()
                .buttonBorderShape(.circle)
                .help("Scan for devices again")
                .accessibilityLabel("Scan again")
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .glassSurface(in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }

    /// The mouse's live DPI, as a digital readout.
    @ViewBuilder
    private var readout: some View {
        let mouse = model.devices.first { $0.id == .mouse }
        if let dpi = mouse?.info?.currentDPI {
            VStack(alignment: .trailing, spacing: 0) {
                HUDLabel("DPI", prominent: false)
                Text(dpi.formatted())
                    .font(.system(size: 17, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.blue)
                    .shadow(color: Theme.blue.opacity(0.3), radius: 3)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// "ACTIVE" in a glowing capsule of the icon's blue.
struct ActivePill: View {
    /// Smaller, for sidebar rows.
    var compact = false

    var body: some View {
        Text("ACTIVE")
            .font(.system(size: compact ? 8.5 : 10, weight: .bold, design: .monospaced))
            .tracking(compact ? 0.8 : 1.4)
            .foregroundStyle(.white)
            .fixedSize()
            .padding(.horizontal, compact ? 6 : 8).padding(.vertical, compact ? 2 : 3)
            .background(Capsule().fill(Theme.accentGradient))
            .overlay(Capsule().strokeBorder(.white.opacity(0.28), lineWidth: 0.75))
            .shadow(color: Theme.logoDeep.opacity(0.4), radius: 3)
            .accessibilityLabel("Active profile")
    }
}

/// An app's icon and name from its bundle ID, or the bare ID if it is not installed.
struct AppLabel: View {
    let bundleID: String

    var body: some View {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            Label {
                Text(FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
            } icon: {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 18, height: 18)
            }
            .help(bundleID)
        } else {
            Label(bundleID, systemImage: "app.dashed")
        }
    }
}

/// A quiet glass pill: "Saving…" while an edit waits, then "Saved".
struct SavedIndicator: View {
    let pending: Bool
    let lastSaved: Date?

    var body: some View {
        Label(pending ? "SAVING…" : "SAVED", systemImage: pending ? "ellipsis.circle" : "checkmark.circle")
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .glassSurface(in: Capsule())
            .opacity(pending || lastSaved != nil ? 1 : 0.6)
            .help("Changes save automatically")
            .accessibilityLabel(pending ? "Saving changes" : "All changes saved")
    }
}

/// A round preview of the light colour, with a little glow.
struct LightSwatch: View {
    static let rainbow = AngularGradient(colors: [.red, .orange, .yellow, .green, .cyan, .blue, .purple, .red],
                                         center: .center)
    let fill: AnyShapeStyle

    var body: some View {
        Circle()
            .fill(fill)
            .frame(width: 28, height: 28)
            .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 1))
            .shadow(color: .white.opacity(0.25), radius: 6)
    }
}

extension KursorCore.RGBColor {
    var swiftUIColor: Color {
        Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }
}

struct PrivacyView: View {
    @State private var inputMonitoringOn = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted

    private struct Item: Identifiable {
        let id = UUID()
        let symbol: String
        let tint: Color
        let title: String
        let when: String
        let detail: String
    }

    private let items: [Item] = [
        Item(symbol: "wifi.slash", tint: Theme.live, title: "Internet", when: "Never",
             detail: "Kursor has no network code: no analytics, no crash reports, no updates checking in."),
        Item(symbol: "keyboard", tint: Theme.blue, title: "Keyboard and mouse", when: "Always",
             detail: "Only their lighting and DPI settings. Kursor reads the replies to its own commands; your typing and clicks are thrown away before they are even copied."),
        Item(symbol: "waveform", tint: Theme.amber, title: "Sound", when: "Music profiles only",
             detail: "Listens to what your Mac plays only while a sound style is on, turns it into a few volume levels, and throws it away. Nothing is recorded."),
        Item(symbol: "internaldrive", tint: Theme.coral, title: "Your data", when: "On this Mac",
             detail: "Your profiles are one small file in Application Support. Lighting changes stay in the devices' temporary memory."),
        Item(symbol: "hand.raised", tint: Color.gray, title: "Typing or clicking for you", when: "Never",
             detail: "Kursor has no Accessibility access, so it cannot control your Mac."),
    ]

    var body: some View {
        ScrollView {
            GlassGroup {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    VStack(alignment: .leading, spacing: 14) {
                        CardHeader(title: "What Kursor can access", symbol: "lock.shield")
                        ForEach(items) { item in row(item) }
                    }
                    .glassCard()
                    permissionsCard
                }
                .padding(Theme.pagePadding)
            }
        }
        .tint(Theme.accent)
        .navigationTitle("Privacy")
        .onAppear {
            inputMonitoringOn = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
        }
    }

    private func row(_ item: Item) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(item.tint)
                .frame(width: 32, height: 32)
                .background(item.tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(item.tint.opacity(0.4), lineWidth: 0.75))
                .shadow(color: item.tint.opacity(0.18), radius: 3)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(item.title).font(.system(.headline, design: .rounded))
                    Spacer()
                    Text(item.when.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .glassSurface(in: Capsule(), lift: false)
                }
                Text(item.detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var permissionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "macOS permissions", symbol: "checkmark.shield")
            permission(title: "Input Monitoring",
                       why: "Needed to talk to the keyboard and mouse.",
                       status: inputMonitoringOn ? "On" : "Off",
                       ok: inputMonitoringOn,
                       pane: "Privacy_ListenEvent")
            permission(title: "Screen & System Audio Recording",
                       why: "Needed only for Music profiles, so the lights can follow your music.",
                       status: nil, ok: true,
                       pane: "Privacy_ScreenCapture")
            Text("After Kursor is rebuilt or updated, macOS may forget Input Monitoring: remove Kursor from the list, add it again, and switch it on.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard()
    }

    private func permission(title: String, why: String, status: String?, ok: Bool, pane: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title).font(.system(.headline, design: .rounded))
                    if let status {
                        Label(status, systemImage: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ok ? Theme.live : Theme.amber)
                    }
                }
                Text(why).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Open Settings") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") {
                    NSWorkspace.shared.open(url)
                }
            }
            .glassButton()
            .buttonBorderShape(.capsule)
        }
    }
}

/// A sideways strip of DPI presets. The pill in the middle is tinted glass; the rest are
/// clear glass over a colour band, so the band shows through as they slide past.
struct DPIScroller: View {
    let presets: [Int]
    @Binding var value: Int
    @State private var centered: Int?
    private let pillWidth: CGFloat = 92

    private func nearest(_ dpi: Int) -> Int? {
        presets.min { abs($0 - dpi) < abs($1 - dpi) }
    }

    private func step(_ by: Int) {
        guard let current = centered ?? nearest(value), let i = presets.firstIndex(of: current) else { return }
        let next = presets[min(max(i + by, 0), presets.count - 1)]
        withAnimation(.snappy) { centered = next }
    }

    var body: some View {
        HStack(spacing: 8) {
            Button { step(-1) } label: { Image(systemName: "chevron.left").frame(width: 22, height: 22) }
                .glassButton().buttonBorderShape(.circle)
                .help("Lower DPI")
            GeometryReader { geo in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 10) {
                        ForEach(presets, id: \.self) { dpi in
                            pill(dpi)
                                .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                    content
                                        .scaleEffect(1 - min(abs(phase.value), 1) * 0.2)
                                        .opacity(1 - min(abs(phase.value), 1) * 0.4)
                                }
                                .id(dpi)
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.vertical, 8)
                }
                .contentMargins(.horizontal, max(0, (geo.size.width - pillWidth) / 2), for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $centered, anchor: .center)
            }
            .frame(height: 76)
            .background(
                Capsule().fill(LinearGradient(colors: [Theme.logoDeep, Theme.logoLight, Theme.logoDeep],
                                              startPoint: .leading, endPoint: .trailing))
                    .opacity(0.35)
                    .padding(.vertical, 18)
            )
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.08),
                                         .init(color: .black, location: 0.92), .init(color: .clear, location: 1)],
                                 startPoint: .leading, endPoint: .trailing))
            Button { step(1) } label: { Image(systemName: "chevron.right").frame(width: 22, height: 22) }
                .glassButton().buttonBorderShape(.circle)
                .help("Higher DPI")
        }
        .onAppear { centered = nearest(value) }
        .onChange(of: value) { _, newValue in
            if centered != newValue { centered = nearest(newValue) }
        }
        .onChange(of: centered) { _, newValue in
            // Ignore the position set to show a value that is not itself a preset.
            guard let newValue, newValue != value, newValue != nearest(value) || presets.contains(value) else { return }
            value = newValue
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("DPI presets")
        .accessibilityValue("\(value) DPI")
    }

    private func pill(_ dpi: Int) -> some View {
        let selected = dpi == centered
        return Button { withAnimation(.snappy) { centered = dpi } } label: {
            VStack(spacing: 0) {
                Text(dpi.formatted())
                    .font(.system(.title3, design: .monospaced).weight(.semibold))
                Text("DPI").font(.system(.caption2, design: .monospaced)).tracking(1.2)
            }
            .frame(width: pillWidth, height: 56)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .shadow(color: selected ? Theme.blue.opacity(0.3) : .clear, radius: 5)
            .glassPill(tinted: selected)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(dpi) DPI")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Live bass / mid / treble bars and the colour being sent, while sound-reactive lighting runs.
struct SoundMeterView: View {
    @ObservedObject var sound: SoundController
    let isActiveProfile: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !isActiveProfile {
                Text("Activate this profile to start listening.").font(.caption).foregroundStyle(.secondary)
            } else if let problem = sound.problem {
                Text(problem).font(.caption).foregroundStyle(Theme.coral)
            } else {
                HStack(alignment: .bottom, spacing: 14) {
                    bar("Bass", sound.meter.levels.bass, Theme.coral)
                    bar("Mid", sound.meter.levels.mid, Theme.amber)
                    bar("Treble", sound.meter.levels.treble, Theme.mint)
                    Circle()
                        .fill(sound.meter.color.swiftUIColor)
                        .frame(width: 28, height: 28)
                        .overlay(Circle().stroke(.white.opacity(0.4), lineWidth: 1))
                        .scaleEffect(sound.meter.levels.beat ? 1.25 : 1)
                        .help("The colour the mouse is showing")
                }
                .padding(12)
                .glassSurface(in: RoundedRectangle(cornerRadius: 16, style: .continuous), lift: false)
                Text("If the bars stay still while music plays, turn on Kursor in System Settings › Privacy & Security › Screen & System Audio Recording.")
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Sound levels")
        .onAppear { sound.meterVisible = true }
        .onDisappear { sound.meterVisible = false }
    }

    private func bar(_ name: String, _ value: Float, _ color: Color) -> some View {
        VStack(spacing: 4) {
            ZStack(alignment: .bottom) {
                Capsule().fill(.white.opacity(0.12))
                Capsule().fill(color).frame(height: max(6, CGFloat(value) * 60))
            }
            .frame(width: 18, height: 60)
            Text(name.uppercased()).font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1)
        }
    }
}

/// Marks a device Kursor supports but hasn't been tried on.
struct UntestedTag: View {
    var body: some View {
        Text("Untested")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Capsule().fill(Theme.amber.opacity(0.18)))
            .foregroundStyle(Theme.amber)
            .help("Should work, not tried on this model yet.")
    }
}


/// Power button that quits Kursor completely (menu bar icon included); nothing stays in the background.
struct QuitButton: View {
    @EnvironmentObject private var model: AppModel
    /// The menu bar panel shows the words too; the sidebar shows just the icon.
    var showsTitle = false
    @State private var confirming = false

    var body: some View {
        Button {
            // The menu bar panel closes when it loses focus, which can take a sheet with it, so
            // there the same question comes as a standard alert instead.
            if showsTitle { confirmWithAlert() } else { confirming = true }
        } label: {
            if showsTitle {
                Label("Quit Kursor", systemImage: "power")
            } else {
                Image(systemName: "power")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.coral)
                    .frame(width: 30, height: 30)
                    .contentShape(Circle())
            }
        }
        .modifier(QuitButtonStyle(showsTitle: showsTitle))
        // Asks first, like Delete Profile does.
        .confirmationDialog("Quit Kursor?", isPresented: $confirming) {
            Button("Quit", role: .destructive) { model.quit() }
        } message: {
            Text(Self.message)
        }
        .help("Quit Kursor")
        .accessibilityLabel("Quit Kursor")
    }

    static let message = "Kursor will stop and close completely. Your keyboard and mouse keep their current lighting."

    private func confirmWithAlert() {
        NSApp.activate()
        let alert = NSAlert()
        alert.messageText = "Quit Kursor?"
        alert.informativeText = Self.message
        alert.alertStyle = .warning
        let quit = alert.addButton(withTitle: "Quit")
        quit.hasDestructiveAction = true
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { model.quit() }
    }
}

private struct QuitButtonStyle: ViewModifier {
    let showsTitle: Bool

    func body(content: Content) -> some View {
        if showsTitle {
            content.glassButton()
        } else {
            content.buttonStyle(.plain).glassSurface(in: Circle(), interactive: true, lift: false)
        }
    }
}

/// Opens Nirav's Buy Me a Coffee page in the default browser. Kursor itself makes no network
/// connection; macOS hands the link to the browser.
struct CoffeeButton: View {
    static let url = URL(string: "https://buymeacoffee.com/niravniyarb")!
    static let yellow = Color(hex: 0xFFDD00)
    /// The menu bar panel shows the words too; the sidebar shows just the round logo.
    var showsTitle = false

    var body: some View {
        if showsTitle {
            Button { NSWorkspace.shared.open(Self.url) } label: {
                Label("Buy me a coffee", systemImage: "cup.and.saucer.fill")
            }
            .glassButton()
            .help("Buy me a coffee")
        } else {
            Button { NSWorkspace.shared.open(Self.url) } label: {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Self.yellow))
                    .overlay(Circle().stroke(.white.opacity(0.35), lineWidth: 1))
                    .shadow(color: Self.yellow.opacity(0.35), radius: 5)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Buy me a coffee")
            .accessibilityLabel("Buy me a coffee")
        }
    }
}
