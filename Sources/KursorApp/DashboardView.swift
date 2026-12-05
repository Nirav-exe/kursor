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
                        Label(profile.name, systemImage: profile.symbol)
                            .tag(SidebarItem.profile(profile.id))
                            .badge(profile.id == model.activeProfileID ? Text("Active") : nil)
                    }
                }
                Section("Kursor") {
                    Label("Devices", systemImage: "cable.connector").tag(SidebarItem.devices)
                    Label("Privacy", systemImage: "lock.shield").tag(SidebarItem.privacy)
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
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
            }
        }
        .onAppear {
            if selection == nil, let id = model.activeProfileID { selection = .profile(id) }
        }
    }
}

// MARK: - Profile editor

struct ProfileEditor: View {
    @EnvironmentObject private var model: AppModel
    @State var profile: Profile

    private enum LightingChoice: String, CaseIterable, Identifiable {
        case off = "Off", solid = "Solid colour", wave = "Wave", sound = "Sound reactive"
        var id: String { rawValue }
    }

    var body: some View {
        Form {
            Section("Profile") {
                TextField("Name", text: $profile.name)
                TextField("Menu bar symbol (SF Symbol name)", text: $profile.symbol)
            }

            Section("Keyboard lighting") {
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
                Slider(value: $profile.keyboard.brightness, in: 0...1) { Text("Brightness") }
            }

            Section("Mouse lighting") {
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
            }

            Section("Mouse DPI") {
                ForEach(profile.mouse.dpiLevels.indices, id: \.self) { index in
                    HStack {
                        Stepper("Level \(index + 1): \(profile.mouse.dpiLevels[index]) DPI",
                                value: $profile.mouse.dpiLevels[index], in: 100...25600, step: 50)
                        Button {
                            profile.mouse.activeDPIIndex = index
                        } label: {
                            Image(systemName: index == profile.mouse.activeDPIIndex ? "largecircle.fill.circle" : "circle")
                        }
                        .buttonStyle(.plain)
                        .help("Use this level when the profile is active")
                    }
                }
                HStack {
                    Button("Add level") { profile.mouse.dpiLevels.append(profile.mouse.dpiLevels.last ?? 800) }
                    Button("Remove last") {
                        guard profile.mouse.dpiLevels.count > 1 else { return }
                        profile.mouse.dpiLevels.removeLast()
                        profile.mouse.activeDPIIndex = min(profile.mouse.activeDPIIndex, profile.mouse.dpiLevels.count - 1)
                    }
                }
            }

            Section("Auto-switch") {
                TextField("App bundle IDs, comma separated", text: Binding(
                    get: { profile.autoActivateBundleIDs.joined(separator: ", ") },
                    set: { profile.autoActivateBundleIDs = $0.split(separator: ",")
                        .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }))
            }

            Section {
                HStack {
                    Button("Delete Profile", role: .destructive) { model.delete(profile) }
                    Spacer()
                    Button("Save") { model.update(profile) }
                    Button("Save and Activate") {
                        model.update(profile)
                        if profile.id != model.activeProfileID { model.activate(profile) }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle(profile.name)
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

struct DevicesView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("Connected devices") {
                ForEach(model.devices) { device in
                    LabeledContent(device.name) {
                        Label(device.detail, systemImage: device.connected ? "checkmark.circle.fill" : "xmark.circle")
                            .foregroundStyle(device.connected ? .green : .secondary)
                    }
                }
            }
            Section {
                Button("Scan again") { model.refreshDevices() }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Devices")
    }
}

struct PrivacyView: View {
    var body: some View {
        Form {
            Section("What Kursor can access") {
                LabeledContent("Internet", value: "Never. Kursor makes no network connections.")
                LabeledContent("Your keyboard and mouse", value: "Only their lighting and settings interfaces.")
                LabeledContent("Audio", value: "Only while sound-reactive lighting is on. Never recorded.")
                LabeledContent("Input Monitoring", value: "Only if you turn on macros or button remapping.")
                LabeledContent("Your data", value: "Profiles are saved on this Mac in Application Support.")
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Privacy")
    }
}
