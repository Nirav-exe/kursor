import AppKit
import KursorCore
import SwiftUI

enum SidebarItem: Hashable {
    case profile(UUID)
    case devices
    case privacy
}

/// The full window: profiles on the left, the selected profile's settings on the right.
struct DashboardView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection: SidebarItem?

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Profiles") {
                    ForEach(model.profiles) { profile in
                        // .tag must be the outermost modifier: after .badge the List could not
                        // match the row, so profile rows could not be selected.
                        Label(profile.name, systemImage: profile.symbol)
                            .badge(profile.id == model.activeProfileID ? Text("Active") : nil)
                            .tag(SidebarItem.profile(profile.id))
                    }
                }
                Section("Kursor") {
                    Label("Devices", systemImage: "cable.connector").tag(SidebarItem.devices)
                    Label("Privacy", systemImage: "lock.shield").tag(SidebarItem.privacy)
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 230)
            .toolbar {
                ToolbarItem {
                    Button { model.addProfile() } label: { Label("New Profile", systemImage: "plus") }
                }
            }
        } detail: {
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
                    .background(GlassBackdrop())
            }
        }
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
                    DeviceStrip()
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
        .background(GlassBackdrop())
        .tint(Theme.mint)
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
            CardHeader(title: "Profile", symbol: profile.symbol)
            TextField("Name", text: $profile.name)
            TextField("Menu bar symbol (SF Symbol name)", text: $profile.symbol)
        }
        .textFieldStyle(.roundedBorder)
        .glassCard()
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
                ColorPicker("Colour", selection: colorBinding(color) { profile.keyboard.lighting = .staticColor($0) },
                            supportsOpacity: false)
            case .wave(let speed):
                Stepper("Speed \(speed)", value: Binding(
                    get: { speed }, set: { profile.keyboard.lighting = .wave(speed: $0) }), in: 1...5)
            case .soundReactive(let style):
                Picker("Style", selection: Binding(
                    get: { style }, set: { profile.keyboard.lighting = .soundReactive($0) })) {
                    ForEach(SoundStyle.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
                }
                Text("Kursor listens to your Mac's audio output only while this mode is on. Nothing is recorded or saved.")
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
                ColorPicker("Colour", selection: colorBinding(color) { profile.mouse.lighting = .staticColor($0) },
                            supportsOpacity: false)
            case .breathing(let color):
                ColorPicker("Colour", selection: colorBinding(color) { profile.mouse.lighting = .breathing($0) },
                            supportsOpacity: false)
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
                                .font(.system(.body, design: .rounded).weight(.semibold))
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
                Stepper("Level \(profile.mouse.activeDPIIndex + 1): \(profile.mouse.dpiLevels[profile.mouse.activeDPIIndex]) DPI",
                        value: $profile.mouse.dpiLevels[profile.mouse.activeDPIIndex], in: 100...25600, step: 50)
            }
            HStack {
                Button("Add level") { profile.mouse.dpiLevels.append(profile.mouse.dpiLevels.last ?? 800) }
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
            Menu("Add an open app") {
                ForEach(Self.openApps(excluding: profile.autoActivateBundleIDs), id: \.bundleID) { app in
                    Button(app.name) { profile.autoActivateBundleIDs.append(app.bundleID) }
                }
            }
            .fixedSize()
        }
        .glassCard()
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

    // MARK: Swatches

    private var keyboardSwatch: AnyShapeStyle {
        switch profile.keyboard.lighting {
        case .off: return AnyShapeStyle(Color.gray.opacity(0.3))
        case .staticColor(let c):
            return AnyShapeStyle(c.swiftUIColor.opacity(0.35 + 0.65 * profile.keyboard.brightness))
        case .wave, .soundReactive, .onboardEffect: return AnyShapeStyle(LightSwatch.rainbow)
        }
    }

    private var mouseSwatch: AnyShapeStyle {
        switch profile.mouse.lighting {
        case .off: return AnyShapeStyle(Color.gray.opacity(0.3))
        case .staticColor(let c), .breathing(let c): return AnyShapeStyle(c.swiftUIColor)
        case .colorCycle: return AnyShapeStyle(LightSwatch.rainbow)
        case .matchKeyboard: return keyboardSwatch
        }
    }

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

    private func colorBinding(_ color: KursorCore.RGBColor, set: @escaping (KursorCore.RGBColor) -> Void) -> Binding<Color> {
        Binding {
            Color(.sRGB, red: Double(color.red) / 255, green: Double(color.green) / 255, blue: Double(color.blue) / 255)
        } set: { newValue in
            guard let c = NSColor(newValue).usingColorSpace(.sRGB) else { return }
            func byte(_ v: CGFloat) -> UInt8 { UInt8(clamping: Int((v * 255).rounded())) }
            set(KursorCore.RGBColor(red: byte(c.redComponent), green: byte(c.greenComponent), blue: byte(c.blueComponent)))
        }
    }
}

// MARK: - Devices and privacy

/// One glass pill per device with a live dot, shown above every profile.
struct DeviceStrip: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            ForEach(model.devices) { device in
                HStack(spacing: 8) {
                    Circle()
                        .fill(device.connected ? Color.green : Color.secondary.opacity(0.4))
                        .frame(width: 8, height: 8)
                    Text(device.name).fontWeight(.medium)
                    Text(device.detail).font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14).padding(.vertical, 8)
                .glassSurface(in: Capsule())
                .accessibilityElement(children: .combine)
            }
            Spacer()
            Button { model.refreshDevices() } label: { Label("Scan again", systemImage: "arrow.clockwise") }
                .glassButton()
                .buttonBorderShape(.capsule)
        }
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
        Label(pending ? "Saving…" : "Saved", systemImage: pending ? "ellipsis.circle" : "checkmark.circle")
            .font(.caption)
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

struct DevicesView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            GlassGroup {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    VStack(alignment: .leading, spacing: 12) {
                        CardHeader(title: "Connected devices", symbol: "cable.connector")
                        ForEach(model.devices) { device in
                            LabeledContent(device.name) {
                                Label(device.detail, systemImage: device.connected ? "checkmark.circle.fill" : "xmark.circle")
                                    .foregroundStyle(device.connected ? .green : .secondary)
                            }
                        }
                    }
                    .glassCard()
                    Button("Scan again") { model.refreshDevices() }
                        .glassButton(prominent: true)
                        .buttonBorderShape(.capsule)
                }
                .padding(Theme.pagePadding)
            }
        }
        .background(GlassBackdrop())
        .tint(Theme.mint)
        .navigationTitle("Devices")
    }
}

struct PrivacyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                CardHeader(title: "What Kursor can access", symbol: "lock.shield")
                LabeledContent("Internet", value: "Never. Kursor makes no network connections.")
                LabeledContent("Your keyboard and mouse", value: "Their lighting and settings channels only.")
                LabeledContent("Input Monitoring", value: "Needed because each device's settings channel shares a USB interface with its typing or clicks. Kursor reads only the replies to its own commands; keystrokes are dropped, never stored or sent.")
                LabeledContent("Audio", value: "Only while sound-reactive lighting is on. Never recorded.")
                LabeledContent("Accessibility", value: "Only if you turn on macros or button remapping.")
                LabeledContent("Your data", value: "Profiles are saved on this Mac in Application Support.")
            }
            .glassCard()
            .padding(Theme.pagePadding)
        }
        .background(GlassBackdrop())
        .navigationTitle("Privacy")
    }
}
