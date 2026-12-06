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
        .background(GlassBackdrop())
        .tint(Theme.accent)
        .navigationTitle("Devices")
    }
}

/// A big glass card for the keyboard or the mouse.
struct DeviceCard: View {
    let device: DeviceStatus
    let profile: Profile?

    private var isKeyboard: Bool { device.id == .keyboard }
    /// Red for the keyboard and blue for the mouse, as in the menu bar mark.
    private var kindColor: Color { isKeyboard ? Theme.red : Theme.blue }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            hero
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(device.connected ? device.name : (isKeyboard ? "Keyboard" : "Mouse"))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .lineLimit(1)
                    if device.untested { UntestedTag() }
                }
                connectionPill
            }
            Rectangle().fill(Theme.rim).frame(height: 1).opacity(0.6)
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
        .glassSurface(in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .glowRim(cornerRadius: Theme.cardRadius, strength: device.connected ? 1 : 0.4)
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
        return ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(0.35))
                .overlay(TechGrid(spacing: 14).clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous)))
            Image(systemName: isKeyboard ? "keyboard" : "computermouse")
                .font(.system(size: 54, weight: .light))
                .foregroundStyle(fill)
                .shadow(color: device.connected ? glow.opacity(0.8) : .clear, radius: 12)
                .shadow(color: device.connected ? glow.opacity(0.4) : .clear, radius: 28)
            HUDLabel(isKeyboard ? "KBD" : "PTR", prominent: false)
                .padding(10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(height: 120)
        .accessibilityHidden(true)
    }

    private var connectionPill: some View {
        HStack(spacing: 7) {
            StatusLight(on: device.connected)
            Text(connectionText).font(.system(size: 12, weight: .semibold, design: .monospaced))
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(Color.white.opacity(0.06)))
        .overlay(Capsule().stroke(device.connected ? Theme.live.opacity(0.35) : Color.white.opacity(0.12), lineWidth: 0.75))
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
                .font(.system(size: 12, weight: .medium, design: .monospaced))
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
                .font(.callout)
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
                .buttonBorderShape(.capsule)
            if let scan = model.lastScan {
                HStack(spacing: 6) {
                    HUDLabel("Last checked", prominent: false)
                    Text(scan, style: .time).font(.system(size: 12, weight: .medium, design: .monospaced))
                }
            }
            Spacer()
            HStack(spacing: 7) {
                StatusLight(on: model.inputMonitoringOn)
                HUDLabel("Input Monitoring", prominent: false)
                Text(model.inputMonitoringOn ? "On" : "Off")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(model.inputMonitoringOn ? Theme.live : Theme.red)
            }
            .accessibilityElement(children: .combine)
            if !model.inputMonitoringOn {
                Button("Open Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .glassButton()
                .buttonBorderShape(.capsule)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .glassSurface(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .glowRim(cornerRadius: 16, strength: 0.6)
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
        return Theme.red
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
