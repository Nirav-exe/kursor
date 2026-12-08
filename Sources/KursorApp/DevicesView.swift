import AppKit
import KursorCore
import SwiftUI

/// The Devices page: one large card per device, then a slim bar to scan again.
struct DevicesView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            GlassGroup {
                VStack(alignment: .leading, spacing: Theme.gap) {
                    HStack(alignment: .top, spacing: Theme.gap) {
                        ForEach(model.devices) { device in
                            DeviceCard(device: device, profile: model.activeProfile)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)   // both cards as tall as the taller one
                    ScanBar()
                }
                .padding(Theme.pagePadding)
            }
        }
        .tint(Theme.accent)
        .navigationTitle("Devices")
    }
}

/// A big glass card for the keyboard or the mouse.
struct DeviceCard: View {
    let device: DeviceStatus
    let profile: Profile?

    private var isKeyboard: Bool { device.id == .keyboard }
    /// The icon's two blues, for the capability chips.
    private var kindColor: Color { isKeyboard ? Theme.logoLight : Theme.logoDeep }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            hero
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(device.connected ? device.name : (isKeyboard ? "Keyboard" : "Mouse"))
                        .font(.system(size: 21, weight: .black, design: .rounded))
                        .lineLimit(1)
                    if device.untested { UntestedTag() }
                }
                connectionPill
            }
            Capsule().fill(Theme.ink.opacity(0.1)).frame(height: 2.5)
            if device.connected, let info = device.info {
                specs(info)
                FlowLayout(spacing: 6) {
                    ForEach(capabilities(info), id: \.self) { Chip(text: $0, glow: kindColor) }
                }
            } else {
                notConnected
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassSurface(in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous),
                      rimStrength: device.connected ? 1 : 0.4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(isKeyboard ? "Keyboard" : "Mouse")
    }

    // MARK: Parts

    /// The device's symbol, glowing in its current light colour; dim when disconnected.
    private var hero: some View {
        let glow = profile.map { isKeyboard ? $0.keyboardGlow : $0.mouseGlow } ?? kindColor
        let fill: AnyShapeStyle = device.connected
            ? (profile.map { isKeyboard ? $0.keyboardSwatch : $0.mouseSwatch } ?? AnyShapeStyle(kindColor))
            : AnyShapeStyle(Color.secondary.opacity(0.35))
        _ = glow
        let tile = RoundedRectangle(cornerRadius: 18, style: .continuous)
        // A panel drawn like the app icon: the blue tile, a white device in the middle with a flat
        // navy shadow, and the current light colour as a sticker dot in the corner.
        return ZStack {
            // Disconnected: the same tile in a quiet grey-blue.
            Color.clear.sticker(in: tile, fill: device.connected ? AnyShapeStyle(Theme.accentGradient)
                                : AnyShapeStyle(Theme.adaptive(0x8C9BC4, 0x3A4470)), lineWidth: Theme.controlOutline,
                                gloss: true)
            TechGrid(spacing: 16, color: .white.opacity(0.18)).clipShape(tile)
            Image(systemName: isKeyboard ? "keyboard.fill" : "computermouse.fill")
                .font(.system(size: 56, weight: .bold))
                .foregroundStyle(device.connected ? Color.white : Color.white.opacity(0.7))
                .shadow(color: Theme.navyInk.opacity(0.45), radius: 0, x: 3, y: 4)
            Circle()
                .fill(device.connected ? fill : AnyShapeStyle(Color.white.opacity(0.3)))
                .frame(width: 20, height: 20)
                .overlay(Circle().stroke(Theme.line, lineWidth: 2))
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            Text(isKeyboard ? "KBD" : "PTR")
                .font(.system(size: 11, weight: .black, design: .rounded)).tracking(1)
                .foregroundStyle(.white.opacity(0.85))
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(height: 124)
        .accessibilityHidden(true)
    }

    private var connectionPill: some View {
        HStack(spacing: 7) {
            StatusLight(on: device.connected)
            Text(connectionText).font(.system(size: 12, weight: .heavy, design: .rounded))
        }
        .padding(.horizontal, 11).padding(.vertical, 5)
        .sticker(in: Capsule(), lineWidth: 2)
    }

    private var connectionText: String {
        guard device.connected else {
            return device.detail == "Needs Input Monitoring" ? "Needs Input Monitoring" : "Not connected"
        }
        return "Connected · \(device.info?.connection.rawValue ?? "USB")"
    }

    private func specs(_ info: DeviceInfo) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 7) {
            row("Protocol", info.protocolName)
            row("USB ID", info.usbID)
            row("Profile", profile?.name ?? "None")
            if !isKeyboard, let dpi = info.currentDPI {
                row("DPI", dpi.formatted())
            }
            row("Lighting", profile.map { isKeyboard ? $0.keyboardLightingName : $0.mouseLightingName } ?? "–")
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            HUDLabel(label, prominent: false)
            Text(value)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .lineLimit(1)
                .textSelection(.enabled)
        }
    }

    private func capabilities(_ info: DeviceInfo) -> [String] {
        var chips: [String] = []
        if let range = info.dpiRange {
            chips.append("DPI \(range.lowerBound.formatted())–\(range.upperBound.formatted())")
        }
        if info.protocolName == "Dynamic Lighting" {
            if let lamps = info.lightZones { chips.append("RGB · \(lamps) lamps") }
        } else if isKeyboard {
            chips.append("Per-key RGB")
        } else if let zones = info.lightZones, zones > 0 {
            chips.append("RGB · \(zones) \(zones == 1 ? "zone" : "zones")")
        }
        chips.append(isKeyboard ? "Music visualiser" : "Music lighting")
        if info.savesToMemory { chips.append("Saves to keyboard memory") }
        return chips
    }

    private var notConnected: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(hint)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HUDLabel("Supported", prominent: false)
            FlowLayout(spacing: 6) {
                ForEach(supported, id: \.self) { Chip(text: $0) }
            }
        }
    }

    private var hint: String {
        if device.detail == "Needs Input Monitoring" {
            return "Kursor can see it, but macOS hasn't allowed it in. Turn on Input Monitoring below, then scan again."
        }
        return isKeyboard ? "Plug in your EvoFox or another Evision keyboard." : "Plug in any Logitech mouse: cable, receiver or Bluetooth."
    }

    private var supported: [String] {
        isKeyboard
            ? ["EvoFox Ronin", "Evision keyboards", "Dynamic Lighting"]
            : ["G502 family", "Logitech HID++ mice", "Dynamic Lighting"]
    }
}

/// Scan again, when the last scan ran, and whether Input Monitoring is on.
struct ScanBar: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(spacing: 14) {
            Button { model.refreshDevices() } label: { Label("Scan again", systemImage: "arrow.clockwise") }
                .glassButton(prominent: true)
            if let scan = model.lastScan {
                HStack(spacing: 6) {
                    HUDLabel("Last checked", prominent: false)
                    Text(scan, style: .time).font(.system(size: 12, weight: .heavy, design: .rounded))
                }
            }
            Spacer()
            HStack(spacing: 7) {
                StatusLight(on: model.inputMonitoringOn)
                HUDLabel("Input Monitoring", prominent: false)
                Text(model.inputMonitoringOn ? "On" : "Off")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(model.inputMonitoringOn ? Theme.okText : Theme.coral)
            }
            .accessibilityElement(children: .combine)
            if !model.inputMonitoringOn {
                Button("Open Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .glassButton()
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .glassSurface(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Lays chips out in rows, wrapping to the next row when one is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row { var indices: [Int] = []; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if needed > width, !row.indices.isEmpty {
                rows.append(row)
                row = Row()
            }
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}

// MARK: - Light previews from a profile

extension Profile {
    var keyboardSwatch: AnyShapeStyle {
        switch keyboard.lighting {
        case .off: return AnyShapeStyle(Color.gray.opacity(0.3))
        case .staticColor(let c):
            return AnyShapeStyle(c.swiftUIColor.opacity(0.35 + 0.65 * keyboard.brightness))
        case .wave, .soundReactive, .onboardEffect: return AnyShapeStyle(LightSwatch.rainbow)
        }
    }

    var mouseSwatch: AnyShapeStyle {
        switch mouse.lighting {
        case .off: return AnyShapeStyle(Color.gray.opacity(0.3))
        case .staticColor(let c), .breathing(let c): return AnyShapeStyle(c.swiftUIColor)
        case .colorCycle: return AnyShapeStyle(LightSwatch.rainbow)
        case .matchKeyboard: return keyboardSwatch
        }
    }

    /// One colour for a glow: the light's own colour, or the device's accent for effects.
    var keyboardGlow: Color {
        if case .staticColor(let c) = keyboard.lighting { return c.swiftUIColor }
        if case .off = keyboard.lighting { return .clear }
        return Theme.logoLight
    }

    var mouseGlow: Color {
        switch mouse.lighting {
        case .staticColor(let c), .breathing(let c): return c.swiftUIColor
        case .off: return .clear
        case .colorCycle: return Theme.blue
        case .matchKeyboard: return keyboardGlow
        }
    }

    var keyboardLightingName: String {
        switch keyboard.lighting {
        case .off: return "Off"
        case .staticColor: return "Solid colour"
        case .wave: return "Wave"
        case .soundReactive(let style): return "Music · \(style.rawValue.capitalized)"
        case .onboardEffect: return "Built-in effect"
        }
    }

    var mouseLightingName: String {
        switch mouse.lighting {
        case .off: return "Off"
        case .staticColor: return "Solid colour"
        case .breathing: return "Breathing"
        case .colorCycle: return "Colour cycle"
        case .matchKeyboard: return "Match keyboard"
        }
    }
}
