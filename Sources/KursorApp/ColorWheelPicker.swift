import SwiftUI
import KursorCore

/// A colour swatch that opens an in-app colour wheel in a popover, in place of macOS's
/// separate Colors window. Changes go straight to `set`, so they take the normal autosave
/// path (debounced, and the keyboard keeps its 1-per-second write throttle).
struct ColorWheelButton: View {
    let title: String
    let color: KursorCore.RGBColor
    let set: (KursorCore.RGBColor) -> Void
    @State private var open = false

    var body: some View {
        LabeledContent(title) {
            Button { open.toggle() } label: {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(color.swiftUIColor)
                    .frame(width: 44, height: 24)
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(.white.opacity(0.35), lineWidth: 1))
                    .shadow(color: color.swiftUIColor.opacity(0.45), radius: 5)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title) \(color.hex)")
            .popover(isPresented: $open, arrowEdge: .bottom) {
                ColorWheelPicker(color: color, set: set)
                    .preferredColorScheme(.dark)
                    .presentationBackground(Theme.background.opacity(0.82))
            }
        }
    }
}

struct ColorWheelPicker: View {
    let color: KursorCore.RGBColor
    let set: (KursorCore.RGBColor) -> Void

    @State private var hsb = HSBColor(hue: 0, saturation: 0, brightness: 1)
    @State private var hexText = ""
    @State private var loaded = false

    static let presets: [KursorCore.RGBColor] = [
        "#FF1E1E", "#FF8000", "#FFD500", "#22E05A", "#00C8FF", "#2F6BFF", "#8A3CFF", "#FF3CB4", "#FFFFFF",
    ].compactMap(KursorCore.RGBColor.init(hex:))

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HUDLabel("Colour")
                Spacer()
                Circle().fill(hsb.rgb.swiftUIColor).frame(width: 18, height: 18)
                    .overlay(Circle().stroke(.white.opacity(0.4), lineWidth: 1))
            }
            HueSaturationWheel(hsb: $hsb)
                .frame(width: 200, height: 200)
                .frame(maxWidth: .infinity)
            HStack(spacing: 8) {
                Image(systemName: "sun.min").foregroundStyle(.secondary)
                Slider(value: $hsb.brightness, in: 0...1) { Text("Brightness") }
                    .labelsHidden()
                Image(systemName: "sun.max.fill").foregroundStyle(.secondary)
            }
            HStack(spacing: 6) {
                ForEach(Self.presets, id: \.self) { preset in
                    Button { hsb = HSBColor(preset) } label: {
                        Circle().fill(preset.swiftUIColor).frame(width: 18, height: 18)
                            .overlay(Circle().stroke(.white.opacity(hsb.rgb == preset ? 0.95 : 0.25),
                                                     lineWidth: hsb.rgb == preset ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(preset.hex)
                }
            }
            HStack {
                Text("Hex").font(.caption).foregroundStyle(.secondary)
                TextField("#RRGGBB", text: $hexText)
                    .font(.system(.body, design: .monospaced))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 110)
                    .onSubmit(applyHex)
                Spacer()
            }
        }
        .padding(16)
        .frame(width: 244)
        .onAppear {
            hsb = HSBColor(color)
            hexText = color.hex
            loaded = true
        }
        .onChange(of: hsb) { _, new in
            guard loaded else { return }
            let rgb = new.rgb
            hexText = rgb.hex
            if rgb != color { set(rgb) }
        }
    }

    private func applyHex() {
        let trimmed = hexText.trimmingCharacters(in: .whitespaces).uppercased()
        if let rgb = KursorCore.RGBColor(hex: trimmed) { hsb = HSBColor(rgb) } else { hexText = hsb.rgb.hex }
    }
}

/// Hue around the circle, saturation from the centre out. Brightness darkens the whole wheel.
struct HueSaturationWheel: View {
    @Binding var hsb: HSBColor

    private static let hues = AngularGradient(
        colors: stride(from: 0.0, through: 1.0, by: 1.0 / 12).map { Color(hue: $0, saturation: 1, brightness: 1) },
        center: .center)

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let radius = size / 2
            let angle = hsb.hue * 2 * .pi
            let knob = CGPoint(x: radius + cos(angle) * hsb.saturation * radius,
                               y: radius + sin(angle) * hsb.saturation * radius)
            ZStack {
                Circle().fill(Self.hues)
                Circle().fill(RadialGradient(colors: [.white, .white.opacity(0)], center: .center,
                                             startRadius: 0, endRadius: radius))
                Circle().fill(.black.opacity(1 - hsb.brightness))
                Circle().stroke(.white.opacity(0.25), lineWidth: 1)
                Circle()
                    .fill(hsb.rgb.swiftUIColor)
                    .frame(width: 22, height: 22)
                    .overlay(Circle().stroke(.white, lineWidth: 2.5))
                    .shadow(color: .black.opacity(0.5), radius: 3, y: 1)
                    .position(knob)
            }
            .frame(width: size, height: size)
            .contentShape(Circle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                let dx = value.location.x - radius, dy = value.location.y - radius
                var hue = atan2(dy, dx) / (2 * .pi)
                if hue < 0 { hue += 1 }
                hsb.hue = hue
                hsb.saturation = min(1, (dx * dx + dy * dy).squareRoot() / radius)
                if hsb.brightness < 0.05 { hsb.brightness = 1 }
            })
            .accessibilityElement()
            .accessibilityLabel("Colour wheel")
            .accessibilityValue(hsb.rgb.hex)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
