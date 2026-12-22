import AppKit
import KursorCore
import IOKit.hid
import SwiftUI
import UniformTypeIdentifiers

enum SidebarItem: Hashable {
    case profile(UUID)
    case devices
    case settings
}

/// The full window: profiles on the left, the selected profile's settings on the right.
struct DashboardView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection: SidebarItem?
    /// Bound, so showing and hiding the sidebar is one state change SwiftUI animates itself.
    @State private var columns: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $columns) {
            // A List, not a ScrollView: macOS draws and hit-tests each List row as its own view, so
            // a click always lands on the row under the pointer. With a ScrollView the rows could be
            // drawn a toolbar's height lower than where clicks were taken, so a click picked the
            // row below.
            List {
                sectionHeader("Profiles").sidebarListRow()
                ForEach(model.profiles) { profile in
                    SidebarRow(title: profile.name.isEmpty ? "Untitled" : profile.name, symbol: profile.symbol,
                               selected: selection == .profile(profile.id),
                               active: profile.id == model.activeProfileID) {
                        selection = .profile(profile.id)
                    }
                    .sidebarListRow()
                }
                sectionHeader(AppVariant.name).padding(.top, 10).sidebarListRow()
                SidebarRow(title: "Devices", symbol: "cable.connector", selected: selection == .devices) { selection = .devices }
                    .sidebarListRow()
                SidebarRow(title: "Settings", symbol: "gearshape", selected: selection == .settings) { selection = .settings }
                    .sidebarListRow()
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.never)
            .background(Theme.sidebar)
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 12) {
                    CoffeeButton()
                    ThemeButton()
                    QuitButton()
                    Spacer()
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
                .background(Theme.sidebar)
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
            case .settings:
                SettingsView()
            case nil:
                ContentUnavailableView("Pick a profile", systemImage: "keyboard",
                                       description: Text("Each profile sets your keyboard and mouse together."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GlassBackdrop())
            .foregroundStyle(Theme.ink, Theme.inkSecondary)
            .fontDesign(.rounded)
            // The page runs up under the title, as in the mockup.
            .toolbarBackground(.hidden, for: .windowToolbar)
            .navigationSplitViewColumnWidth(min: 560, ideal: 670)
        }
        .navigationSubtitle(AppVariant.isDevelopment ? AppVariant.name : "")
        .tint(Theme.accent)
        .kursorTheme()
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

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .black, design: .rounded))
            .tracking(1.6)
            .foregroundStyle(Theme.sidebarText.opacity(0.5))
            .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, 2)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A sidebar row: a small blue icon and a bold label; the selected row is a white keycap with the
/// icon's coral, amber and mint stripe down its left edge, in both themes.
struct SidebarRow: View {
    let title: String
    let symbol: String
    let selected: Bool
    var active = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .resizable().scaledToFit()
                    .fontWeight(.bold)
                    .frame(width: 16, height: 16)
                    .foregroundStyle(selected ? Theme.logoDeep : Theme.sidebarIcon)
                Text(title)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(selected ? Theme.navyInk : Theme.sidebarText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if active { ActivePill(compact: true) }
            }
            .padding(.leading, selected ? 18 : 10).padding(.trailing, 8)
            .frame(height: 40)
            .background { if selected { keycap } }
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(active ? "\(title), active" : title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var keycap: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return ZStack(alignment: .leading) {
            shape.fill(Theme.paperGradient)
            KeycapStripes(vertical: true).frame(width: 7)
        }
        .clipShape(shape)
        .overlay(shape.stroke(Theme.sidebarOutline, lineWidth: Theme.controlOutline))
        .background(shape.fill(Theme.sidebarShadow).offset(Theme.controlShadow))
    }
}

private extension View {
    /// A sidebar row with the sticker look: no system highlight, separator or background, and
    /// the same 6 pt gaps as before.
    func sidebarListRow() -> some View {
        listRowInsets(EdgeInsets(top: 3, leading: 12, bottom: 3, trailing: 12))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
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
                    .fixedSize(horizontal: false, vertical: true)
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
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Name & icon", symbol: "character.cursor.ibeam")
            TextField("Name", text: $profile.name)
                .textFieldStyle(StickerFieldStyle())
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 9) {
                    ForEach(iconChoices, id: \.self) { symbol in
                        let selected = symbol == profile.symbol
                        Button { profile.symbol = symbol } label: {
                            Image(systemName: symbol)
                                .font(.system(size: 16, weight: .bold))
                                .frame(width: 38, height: 38)
                        }
                        .buttonStyle(KeycapButtonStyle(selected: selected))
                        .help("Use this icon")
                        .accessibilityLabel(symbol.replacingOccurrences(of: ".", with: " "))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.top, 2).padding(.bottom, 7).padding(.horizontal, 2)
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
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CardHeader(title: "Keyboard", symbol: "keyboard")
                Spacer()
                LightSwatch(fill: keyboardSwatch)
                    .accessibilityLabel("Keyboard lighting preview")
            }
            StickerMenu(selection: lightingChoice, options: LightingChoice.allCases) { $0.rawValue }
                .labeled("Mode")
            switch profile.keyboard.lighting {
            case .staticColor(let color):
                ColorWheelButton(title: "Colour", color: color) { profile.keyboard.lighting = .staticColor($0) }
            case .wave(let speed):
                StickerSlider(value: Binding(get: { Double(speed) },
                                             set: { profile.keyboard.lighting = .wave(speed: Int($0.rounded())) }),
                              range: 1...5, step: 1, label: "Wave speed")
                    .labeled("Speed")
            case .soundReactive(let style):
                StickerMenu(selection: Binding(get: { style }, set: { profile.keyboard.lighting = .soundReactive($0) }),
                            options: SoundStyle.allCases) { $0.rawValue.capitalized }
                    .labeled("Style")
                SoundMeterView(sound: model.sound, isActiveProfile: profile.id == model.activeProfileID)
                Text("Kursor listens to your Mac's audio output only while this mode is on. Nothing is recorded or saved. Spectrum: bass to treble from left to right, bars rising with the music. Pulse: the whole keyboard brightens with the volume. Ripple: beats send rings of colour outward. A mouse set to Match keyboard follows along. Live colours are never saved to the keyboard.")
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            default:
                EmptyView()
            }
            StickerSlider(value: $profile.keyboard.brightness, label: "Brightness")
                .labeled("Brightness")
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .glassCard()
    }

    private var mouseLightingCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                CardHeader(title: "Mouse lighting", symbol: "computermouse")
                Spacer()
                LightSwatch(fill: mouseSwatch)
                    .accessibilityLabel("Mouse lighting preview")
            }
            StickerMenu(selection: mouseLightingChoice, options: MouseLightingChoice.allCases) { $0.rawValue }
                .labeled("Mode")
            switch profile.mouse.lighting {
            case .staticColor(let color):
                ColorWheelButton(title: "Colour", color: color) { profile.mouse.lighting = .staticColor($0) }
            case .breathing(let color):
                ColorWheelButton(title: "Colour", color: color) { profile.mouse.lighting = .breathing($0) }
            default:
                EmptyView()
            }
            Text("Logo and DPI strip. The number of lit DPI LEDs still shows the DPI level.")
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .glassCard()
    }

    private var dpiCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                CardHeader(title: "Mouse DPI", symbol: "gauge.with.dots.needle.50percent")
                Spacer()
                HUDLabel("Max \((model.dpiCapability.presets.last ?? 25600).formatted())", prominent: false)
            }
            HStack(spacing: 10) {
                ForEach(profile.mouse.dpiLevels.indices, id: \.self) { index in
                    let active = index == profile.mouse.activeDPIIndex
                    Button {
                        profile.mouse.activeDPIIndex = index
                    } label: {
                        VStack(spacing: 2) {
                            Text(profile.mouse.dpiLevels[index].formatted())
                                .font(.system(size: 16, weight: .bold, design: .monospaced)).fontDesign(.monospaced)
                            Text("Level \(index + 1)")
                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                .opacity(active ? 0.85 : 0.55)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                    }
                    .buttonStyle(KeycapButtonStyle(selected: active, radius: 15, depth: 5))
                    .help("Use this level when the profile is active")
                    .accessibilityLabel("Level \(index + 1), \(profile.mouse.dpiLevels[index]) DPI")
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.bottom, 4)
            if profile.mouse.dpiLevels.indices.contains(profile.mouse.activeDPIIndex) {
                DPIScroller(presets: model.dpiCapability.presets,
                            value: $profile.mouse.dpiLevels[profile.mouse.activeDPIIndex])
            }
            HStack(spacing: 10) {
                Button("Add level") {
                    profile.mouse.dpiLevels.append(model.dpiCapability.newLevel(after: profile.mouse.dpiLevels))
                    profile.mouse.activeDPIIndex = profile.mouse.dpiLevels.count - 1
                }
                Button("Remove last") {
                    guard profile.mouse.dpiLevels.count > 1 else { return }
                    profile.mouse.dpiLevels.removeLast()
                    profile.mouse.activeDPIIndex = min(profile.mouse.activeDPIIndex, profile.mouse.dpiLevels.count - 1)
                }
                .disabled(profile.mouse.dpiLevels.count <= 1)
            }
            .glassButton()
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
            Text("Kursor switches to this profile when one of these apps comes to the front, and back when you leave for an app no profile lists.")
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
                .buttonStyle(StickerButtonStyle(fill: Theme.coral))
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

// MARK: - Devices and settings

/// The top of every profile page: its icon and name, whether it is active, and a live
/// readout of the devices and the mouse's DPI.
struct ProfileHeader: View {
    @EnvironmentObject private var model: AppModel
    let profile: Profile

    private var isActive: Bool { profile.id == model.activeProfileID }

    var body: some View {
        HStack(spacing: 16) {
            IconTile(symbol: profile.symbol, size: 58, glyph: 27)
            VStack(alignment: .leading, spacing: 4) {
                HUDLabel("Profile", prominent: false)
                HStack(spacing: 12) {
                    Text(profile.name.isEmpty ? "Untitled" : profile.name)
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    if isActive { ActivePill() }
                }
            }
            Spacer(minLength: 12)
            HStack(spacing: 10) {
                ForEach(model.devices) { device in
                    HStack(spacing: 7) {
                        StatusLight(on: device.connected, size: 9)
                        Text(device.id == .keyboard ? "Keyboard" : "Mouse")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                        if device.untested { UntestedTag() }
                    }
                    .padding(.horizontal, 11).padding(.vertical, 6)
                    .sticker(in: Capsule())
                    .help("\(device.name): \(device.detail)")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(device.name), \(device.connected ? "connected" : "not connected")")
                }
                readout
                Button { model.refreshDevices() } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(RoundStickerButtonStyle(size: 36))
                .help("Scan for devices again")
                .accessibilityLabel("Scan again")
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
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
                    .font(.system(size: 17, weight: .bold, design: .monospaced)).fontDesign(.monospaced)
            }
            .padding(.horizontal, 4)
            .accessibilityElement(children: .combine)
        }
    }
}

/// "ACTIVE": on the profile header, the icon's blue with its three stripes along the bottom; in
/// the sidebar, a small mint pill.
struct ActivePill: View {
    /// Smaller and mint, for sidebar rows.
    var compact = false

    var body: some View {
        Group {
            if compact {
                Text("ACTIVE")
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .tracking(1)
                    .foregroundStyle(Theme.navyInk)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Theme.mint))
                    .overlay(Capsule().stroke(Theme.navyInk, lineWidth: 2))
            } else {
                Text("ACTIVE")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 11).padding(.top, 5).padding(.bottom, 7)
                    .background {
                        ZStack(alignment: .bottom) {
                            Theme.accentGradient
                            KeycapStripes().frame(height: 3)
                        }
                        .clipShape(Capsule())
                    }
                    .overlay(Capsule().stroke(Theme.line, lineWidth: Theme.controlOutline))
                    .background(Capsule().fill(Theme.shadow).offset(Theme.controlShadow))
            }
        }
        .fixedSize()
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

/// A quiet sticker: "Saving…" while an edit waits, then "Saved".
struct SavedIndicator: View {
    let pending: Bool
    let lastSaved: Date?

    var body: some View {
        Label(pending ? "SAVING…" : "SAVED", systemImage: pending ? "ellipsis.circle" : "checkmark.circle")
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .sticker(in: Capsule(), lift: false, lineWidth: 2)
            .opacity(pending || lastSaved != nil ? 1 : 0.6)
            .help("Changes save automatically")
            .accessibilityLabel(pending ? "Saving changes" : "All changes saved")
    }
}

/// A round preview of the light colour, as a sticker.
struct LightSwatch: View {
    static let rainbow = AngularGradient(colors: [.red, .orange, .yellow, .green, .cyan, .blue, .purple, .red],
                                         center: .center)
    let fill: AnyShapeStyle

    var body: some View {
        Circle()
            .fill(fill)
            .frame(width: 34, height: 34)
            .overlay(Circle().stroke(Theme.line, lineWidth: 3))
            .background(Circle().fill(Theme.shadow).offset(Theme.controlShadow))
    }
}

extension KursorCore.RGBColor {
    var swiftUIColor: Color {
        Color(.sRGB, red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255)
    }
}

struct SettingsView: View {
    @State private var inputMonitoringOn = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
    /// nil until the first check finishes.
    @State private var update: UpdateStatus?
    @State private var checking = false
    @State private var lastChecked: Date?

    private static let version =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"

    var body: some View {
        ScrollView {
            GlassGroup {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    updatesCard
                    permissionsCard
                    Link("What Kursor can access: read the privacy notes on GitHub",
                         destination: URL(string: "https://github.com/Nirav-exe/kursor#privacy-and-security")!)
                        .font(.callout)
                }
                .padding(Theme.pagePadding)
            }
        }
        .tint(Theme.accent)
        .navigationTitle("Settings")
        .onAppear {
            inputMonitoringOn = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
            checkForUpdate()
        }
    }

    /// Runs each time the page opens and from Check now. Only asks; never downloads.
    private func checkForUpdate() {
        guard !checking else { return }
        checking = true
        Task {
            update = await UpdateChecker(installed: Self.version).check()
            lastChecked = Date()
            checking = false
        }
    }

    private var updatesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardHeader(title: "Updates", symbol: "arrow.triangle.2.circlepath")
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Kursor \(Self.version)").font(.system(size: 15, weight: .black, design: .rounded))
                    updateStatusLine
                }
                Spacer()
                if !checking, case .updateAvailable(_, let url) = update {
                    Button("Download") { NSWorkspace.shared.open(url) }
                        .glassButton(prominent: true)
                        .help("Open the release page in your browser")
                }
            }
            HStack(spacing: 14) {
                Button { checkForUpdate() } label: { Label("Check now", systemImage: "arrow.clockwise") }
                    .glassButton()
                    .disabled(checking)
                if let lastChecked {
                    HStack(spacing: 6) {
                        HUDLabel("Last checked", prominent: false)
                        Text(lastChecked, style: .time).font(.system(size: 12, weight: .heavy, design: .rounded))
                    }
                }
            }
            Text("Kursor asks GitHub for the latest version when you open this page or press Check now. It never downloads or installs anything by itself.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .glassCard()
    }

    @ViewBuilder private var updateStatusLine: some View {
        if checking {
            Text("Checking…").font(.callout).foregroundStyle(.secondary)
        } else {
            switch update {
            case .upToDate:
                Label("You're up to date (\(Self.version))", systemImage: "checkmark.circle.fill")
                    .font(.callout.weight(.semibold)).foregroundStyle(Theme.okText)
            case .updateAvailable(let version, _):
                Label("Version \(version) is available", systemImage: "arrow.down.circle.fill")
                    .font(.callout.weight(.semibold)).foregroundStyle(Theme.accent)
            case .failed(let reason):
                Text("Couldn't check: \(reason)").font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            case nil:
                EmptyView()
            }
        }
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
                    Text(title).font(.system(size: 15, weight: .black, design: .rounded))
                    if let status {
                        Label(status, systemImage: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ok ? Theme.okText : Theme.amber)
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
            Button { step(-1) } label: { Image(systemName: "chevron.left") }
                .buttonStyle(RoundStickerButtonStyle(size: 34))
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
                    .padding(.vertical, 10)
                }
                .contentMargins(.horizontal, max(0, (geo.size.width - pillWidth) / 2), for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $centered, anchor: .center)
            }
            .frame(height: 66)
            .clipShape(Capsule())
            .background(
                // A white (Dark: control) outlined track with the icon's stripes along its foot.
                Capsule().fill(Theme.control)
                    .overlay(Theme.stripeGradient.frame(height: 5), alignment: .bottom)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Theme.line, lineWidth: Theme.controlOutline))
                    .padding(.vertical, 6)
            )
            Button { step(1) } label: { Image(systemName: "chevron.right") }
                .buttonStyle(RoundStickerButtonStyle(size: 34))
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
            Text(dpi.formatted())
                .font(.system(size: selected ? 19 : 14, weight: .bold, design: .monospaced)).fontDesign(.monospaced)
                .frame(width: pillWidth, height: 40)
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
                        .overlay(Circle().stroke(Theme.line, lineWidth: 2))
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
                Capsule().fill(Theme.field)
                Capsule().fill(color).frame(height: max(6, CGFloat(value) * 60))
            }
            .frame(width: 18, height: 60)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Theme.line, lineWidth: 2))
            Text(name.uppercased()).font(.system(size: 9, weight: .heavy, design: .rounded)).tracking(0.8)
        }
    }
}

/// Marks a device Kursor supports but hasn't been tried on.
struct UntestedTag: View {
    var body: some View {
        Text("Untested")
            .font(.system(size: 10, weight: .black, design: .rounded))
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(Capsule().fill(Theme.amber))
            .overlay(Capsule().stroke(Theme.navyInk, lineWidth: 1.5))
            .foregroundStyle(Theme.navyInk)
            .help("Should work, not tried on this model yet.")
    }
}


/// Power button that quits Kursor completely (menu bar icon included); nothing stays in the background.
struct QuitButton: View {
    @EnvironmentObject private var model: AppModel
    /// The menu bar panel shows the words too; the sidebar shows just the icon.
    var showsTitle = false
    /// In the menu bar panel the question comes as a standard alert.
    var inMenuBar = false
    @State private var confirming = false

    var body: some View {
        Button {
            // The menu bar panel closes when it loses focus, which can take a sheet with it, so
            // there the same question comes as a standard alert instead.
            if showsTitle || inMenuBar { confirmWithAlert() } else { confirming = true }
        } label: {
            if showsTitle {
                Label("Quit Kursor", systemImage: "power")
            } else {
                Image(systemName: "power")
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
            content.buttonStyle(RoundStickerButtonStyle(fill: Theme.coral, glyph: .white, size: 32))
        }
    }
}

/// Opens Nirav's Buy Me a Coffee page in the default browser. Kursor itself connects to nothing
/// here; macOS hands the link to the browser.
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
            }
            .buttonStyle(RoundStickerButtonStyle(fill: Self.yellow, glyph: Theme.navyInk, size: 32))
            .help("Buy me a coffee")
            .accessibilityLabel("Buy me a coffee")
        }
    }
}
