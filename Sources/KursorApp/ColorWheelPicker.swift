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
        Button { open.toggle() } label: {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(color.swiftUIColor)
                .frame(width: 70, height: 30)
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(Theme.line, lineWidth: Theme.controlOutline))
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.shadow).offset(Theme.controlShadow))
        }
        .buttonStyle(.plain)
        .help("Pick a colour")
        .accessibilityLabel("\(title) \(color.hex)")
        .popover(isPresented: $open, arrowEdge: .bottom) {
            ColorWheelPicker(color: color, set: set)
                .presentationBackground(Theme.page)
                .kursorTheme()
        }
        .labeled(title)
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
                Circle().fill(hsb.rgb.swiftUIColor).frame(width: 26, height: 26)
                    .overlay(Circle().stroke(Theme.line, lineWidth: 2.5))
                    .background(Circle().fill(Theme.shadow).offset(x: 2, y: 3))
            }
            HueSaturationWheel(hsb: $hsb)
                .frame(width: 200, height: 200)
                .frame(maxWidth: .infinity)
            HStack(spacing: 8) {
                Image(systemName: "sun.min").foregroundStyle(.secondary)
                StickerSlider(value: $hsb.brightness, label: "Brightness")
                Image(systemName: "sun.max.fill").foregroundStyle(.secondary)
            }
            HStack(spacing: 4) {
                ForEach(Self.presets, id: \.self) { preset in
                    let on = hsb.rgb == preset
                    Button { hsb = HSBColor(preset) } label: {
                        Circle().fill(preset.swiftUIColor).frame(width: 18, height: 18)
                            .overlay(Circle().stroke(Theme.line, lineWidth: 2))
                            .padding(2.5)
                            .overlay(Circle().stroke(on ? Theme.logoDeep : .clear, lineWidth: 2.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(preset.hex)
                }
            }
            HStack {
                HUDLabel("Hex", prominent: false)
                TextField("#RRGGBB", text: $hexText)
                    .textFieldStyle(StickerFieldStyle(mono: true))
                    .frame(width: 120)
                    .onSubmit(applyHex)
                Spacer()
            }
        }
        .padding(18)
        .frame(width: 276)
        .foregroundStyle(Theme.ink, Theme.inkSecondary)
        .fontDesign(.rounded)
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
                Circle().stroke(Theme.line, lineWidth: 3)
                Circle()
                    .fill(hsb.rgb.swiftUIColor)
                    .frame(width: 24, height: 24)
                    .overlay(Circle().stroke(.white, lineWidth: 3))
                    .overlay(Circle().inset(by: -1.5).stroke(Theme.navyInk, lineWidth: 1.5))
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
