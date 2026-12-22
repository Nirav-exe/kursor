import AppKit
import SwiftUI

/// Kursor's look is its app icon (Resources/icon/AppIcon.svg) turned into an interface: chunky
/// "stickers" (cards, keycaps, menus, chips) with thick outlines and flat offset shadows, like the
/// icon's "|" and "<", the icon's blue gradient for everything selected, and its three keycap
/// stripes (coral, amber, mint) for status. Two themes, Light (white) and Dark (black), come from
/// the same views: every colour that differs is a dynamic token below, resolved by the window's
/// appearance. See docs/design.md and docs/design/logo-style-themes.html.
enum Theme {
    /// A colour that is `light` in the Light theme and `dark` in the Dark theme.
    static func adaptive(_ light: UInt32, _ dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(hex: dark).withAlphaComponent(darkAlpha)
                : NSColor(hex: light).withAlphaComponent(lightAlpha)
        })
    }

    // Fixed colours, the same in both themes.
    /// The icon's tile: a blue gradient from top left to bottom right.
    static let logoLight = Color(hex: 0x5B9BFF)
    static let logoDeep = Color(hex: 0x2B4FE6)
    /// The icon's navy outline: text on white keycaps, mint and amber pills, and the coffee cup.
    static let navyInk = Color(hex: 0x151A3D)
    static let paperCool = Color(hex: 0xE6ECFF)
    /// Warnings and destructive actions (Quit, Delete, errors).
    static let coral = Color(hex: 0xFF6B4A)
    /// "Untested", and things that need a look.
    static let amber = Color(hex: 0xFFC23D)
    /// Connected, live and active.
    static let mint = Color(hex: 0x35D49A)
    static let blue = logoLight
    static let live = mint
    static let accent = logoDeep
    static let accentGradient = LinearGradient(colors: [logoLight, logoDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
    /// The white keycap of the selected sidebar row, in both themes.
    static let paperGradient = LinearGradient(colors: [.white, paperCool], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let stripeGradient = LinearGradient(colors: [coral, amber, mint, logoLight], startPoint: .leading, endPoint: .trailing)

    // Theme colours: Light, then Dark.
    /// The page behind the cards.
    static let page = adaptive(0xF4F6FB, 0x0B0D14)
    /// The page's dot grid and the "|<" watermark.
    static let pageDot = adaptive(0x151A3D, 0xFFFFFF, lightAlpha: 0.07, darkAlpha: 0.06)
    static let watermark = adaptive(0x151A3D, 0xFFFFFF)
    static let sidebar = adaptive(0xE9EEF8, 0x11141F)
    static let sidebarText = adaptive(0x151A3D, 0xDDE5FF)
    static let sidebarIcon = adaptive(0x2B4FE6, 0x8FB4FF)
    /// The selected sidebar keycap's outline and shadow.
    static let sidebarOutline = adaptive(0x151A3D, 0x05060B)
    static let sidebarShadow = adaptive(0x151A3D, 0x000000, lightAlpha: 0.25)
    /// Text: navy on Light, white on Dark.
    static let ink = adaptive(0x151A3D, 0xFFFFFF)
    static let inkSecondary = adaptive(0x151A3D, 0xAFC0E8, lightAlpha: 0.6, darkAlpha: 0.75)
    static let textSecondary = inkSecondary
    /// Green "On" text, readable on both card colours.
    static let okText = adaptive(0x16A06C, 0x35D49A)
    /// Every outline.
    static let line = adaptive(0x151A3D, 0x05060B)
    /// The flat offset shadow under cards and controls.
    static let shadow = adaptive(0x151A3D, 0x000000, lightAlpha: 0.22, darkAlpha: 0.75)
    /// A card's body, top left to bottom right.
    static let cardGradient = LinearGradient(colors: [adaptive(0xFFFFFF, 0x1B2040, lightAlpha: 0.92, darkAlpha: 0.92),
                                                      adaptive(0xEEF2FF, 0x151933, lightAlpha: 0.85, darkAlpha: 0.92)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing)
    /// Keycaps, menus, chips and buttons.
    static let control = adaptive(0xFFFFFF, 0x232A4D)
    /// Text fields and slider tracks.
    static let field = adaptive(0xFFFFFF, 0x121630)
    /// The solid edge under a keycap.
    static let depth = adaptive(0x151A3D, 0x05060B)
    /// The gloss streak along a card's top left.
    static let gloss = adaptive(0xFFFFFF, 0xFFFFFF, lightAlpha: 0.95, darkAlpha: 0.06)
    /// A 1 pt highlight inside a card's top edge (Dark only).
    static let innerHighlight = adaptive(0xFFFFFF, 0xFFFFFF, lightAlpha: 0, darkAlpha: 0.08)

    /// The icon's gloss: white at the top, gone by the middle.
    static let sheen = LinearGradient(stops: [
        .init(color: .white.opacity(0.35), location: 0),
        .init(color: .white.opacity(0), location: 0.5),
    ], startPoint: .top, endPoint: .bottom)

    /// Outlines: 3 pt on cards, 2.5 pt on controls. Flat shadows with no blur: cards (5, 7),
    /// controls (3, 4).
    static let outline: CGFloat = 3
    static let controlOutline: CGFloat = 2.5
    static let shadowOffset = CGSize(width: 5, height: 7)
    static let controlShadow = CGSize(width: 3, height: 4)

    static let cardRadius: CGFloat = 26
    static let gap: CGFloat = 18
    static let cardPadding: CGFloat = 18
    static let pagePadding: CGFloat = 26
}

/// A saved theme: "light", "dark", or empty to follow the macOS appearance. The dashboard and the
/// menu bar panel each have their own, so switching one never changes the other.
enum ThemeChoice {
    static let key = "theme"
    static let menuBarKey = "menuBarTheme"
    static func scheme(_ stored: String) -> ColorScheme? {
        switch stored {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }
}

extension View {
    /// Applies the dashboard's saved theme (or the macOS appearance) to its window or a popover.
    func kursorTheme() -> some View { modifier(KursorThemeModifier()) }
    /// Applies the menu bar panel's own saved theme (or the macOS appearance) to the panel only.
    func menuBarTheme() -> some View { modifier(MenuBarThemeModifier()) }
}

/// macOS ignores `preferredColorScheme` in a MenuBarExtra panel, so this sets the appearance of
/// the panel's window itself.
private struct MenuBarThemeModifier: ViewModifier {
    @AppStorage(ThemeChoice.menuBarKey) private var theme = ""
    func body(content: Content) -> some View {
        content.background(WindowAppearance(scheme: ThemeChoice.scheme(theme)))
    }
}

private struct WindowAppearance: NSViewRepresentable {
    let scheme: ColorScheme?

    final class Probe: NSView {
        var wanted: NSAppearance? { didSet { window?.appearance = wanted } }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.appearance = wanted
        }
    }

    func makeNSView(context: Context) -> Probe { Probe() }
    func updateNSView(_ view: Probe, context: Context) {
        view.wanted = scheme.flatMap { NSAppearance(named: $0 == .dark ? .darkAqua : .aqua) }
    }
}

private struct KursorThemeModifier: ViewModifier {
    @AppStorage(ThemeChoice.key) private var theme = ""
    func body(content: Content) -> some View {
        content.preferredColorScheme(ThemeChoice.scheme(theme))
    }
}

/// The page: a plain Light or Dark background with a faint dot grid, and a giant faint "|<"
/// watermark of the icon (the bar with its three stripes, and the dart) bottom right.
struct GlassBackdrop: View {
    /// The menu bar panel leaves the watermark out.
    var watermark = true

    var body: some View {
        ZStack {
            Theme.page
            TechGrid(spacing: 24, color: Theme.pageDot)
            if watermark {
                GeometryReader { geo in
                    LogoWatermark()
                        .frame(width: 520, height: 520)
                        .position(x: geo.size.width - 200, y: geo.size.height - 220)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The icon's "|<", drawn from the icon's own coordinates (AppIcon.svg, 1024 units): the shapes
/// at 6 % of the text colour, the stripes at 25 %.
struct LogoWatermark: View {
    var body: some View {
        Canvas { context, size in
            let k = min(size.width, size.height) / 1024
            func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: x * k, y: y * k, width: w * k, height: h * k) }
            let shape = GraphicsContext.Shading.color(Theme.watermark.opacity(0.06))
            let bar = Path(roundedRect: r(282, 262, 128, 500), cornerRadius: 40 * k)
            context.fill(bar, with: shape)
            context.drawLayer { layer in
                layer.clip(to: bar)
                layer.opacity = 0.25
                layer.fill(Path(r(270, 590, 160, 40)), with: .color(Theme.coral))
                layer.fill(Path(r(270, 648, 160, 40)), with: .color(Theme.amber))
                layer.fill(Path(r(270, 706, 160, 40)), with: .color(Theme.mint))
            }
            var dart = Path()
            dart.move(to: CGPoint(x: 446 * k, y: 512 * k))
            dart.addLine(to: CGPoint(x: 752 * k, y: 262 * k))
            dart.addLine(to: CGPoint(x: 590 * k, y: 512 * k))
            dart.addLine(to: CGPoint(x: 752 * k, y: 762 * k))
            dart.closeSubpath()
            context.fill(dart, with: shape)
        }
    }
}

/// The icon's three keycap stripes, coral, amber and mint, side by side.
struct KeycapStripes: View {
    var vertical = false

    var body: some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            Theme.coral
            Theme.amber
            Theme.mint
        }
        .accessibilityHidden(true)
    }
}

/// A faint dot grid, for the device panels. Nothing animates.
struct TechGrid: View {
    var spacing: CGFloat = 28
    var color: Color = Theme.pageDot

    var body: some View {
        Canvas { context, size in
            var dots = Path()
            var y: CGFloat = spacing / 2
            while y <= size.height {
                var x: CGFloat = spacing / 2
                while x <= size.width { dots.addEllipse(in: CGRect(x: x - 1.3, y: y - 1.3, width: 2.6, height: 2.6)); x += spacing }
                y += spacing
            }
            context.fill(dots, with: .color(color))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Stickers

extension View {
    /// A card: a frosted body (Liquid Glass behind it on macOS 26), a thick outline, a flat shadow,
    /// a gloss streak along the top left and, in Dark, a faint highlight inside the top edge. Solid
    /// strokes only (masks are fine): a gradient stroke made the split view snap instead of
    /// animating when the sidebar opened.
    func glassSurface<S: Shape>(in shape: S, tint: Color? = nil, interactive: Bool = false,
                                rimStrength: Double = 1, lift: Bool = true) -> some View {
        frostedBody(in: shape, tint: tint)
            .overlay(alignment: .topLeading) {
                GeometryReader { geo in
                    Capsule()
                        .fill(LinearGradient(colors: [Theme.gloss, .clear], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * 0.55, height: 9)
                        .offset(x: 14, y: 6)
                }
                .clipShape(shape)
                .allowsHitTesting(false)
            }
            .overlay(
                shape.stroke(Theme.innerHighlight, lineWidth: 5)
                    .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .clear, location: 0.12)],
                                         startPoint: .top, endPoint: .bottom))
                    .allowsHitTesting(false)
            )
            .overlay(shape.stroke(Theme.line.opacity(rimStrength), lineWidth: Theme.outline).allowsHitTesting(false))
            .background(shape.fill(lift ? Theme.shadow : .clear).offset(Theme.shadowOffset))
    }

    @ViewBuilder
    private func frostedBody<S: Shape>(in shape: S, tint: Color?) -> some View {
        let body = tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(Theme.cardGradient)
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            self.background(shape.fill(body)).glassEffect(Glass.regular, in: shape)
        } else {
            self.background(shape.fill(body)).background(.ultraThinMaterial, in: shape)
        }
        #else
        self.background(shape.fill(body)).background(.ultraThinMaterial, in: shape)
        #endif
    }

    /// A solid sticker: a fill, the icon's gloss, an outline and a flat shadow.
    func sticker<S: Shape>(in shape: S, fill: AnyShapeStyle = AnyShapeStyle(Theme.control),
                           outline: Color = Theme.line, lift: Bool = true, lineWidth: CGFloat = Theme.controlOutline,
                           shadow: CGSize = Theme.controlShadow, shadowColor: Color = Theme.shadow,
                           gloss: Bool = false) -> some View {
        background {
            ZStack {
                if lift { shape.fill(shadowColor).offset(shadow) }
                shape.fill(fill)
                if gloss { shape.fill(Theme.sheen) }
            }
        }
        .overlay(shape.stroke(outline, lineWidth: lineWidth).allowsHitTesting(false))
    }

    func glassCard() -> some View {
        padding(Theme.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }

    /// A chunky sticker button: the control colour, or the icon's blue when prominent.
    func glassButton(prominent: Bool = false) -> some View {
        buttonStyle(StickerButtonStyle(prominent: prominent))
    }

    /// A sticker capsule: blue when selected, nothing otherwise (for the DPI scroller).
    func glassPill(tinted: Bool) -> some View {
        foregroundStyle(tinted ? Color.white : Theme.ink.opacity(0.45))
            .sticker(in: Capsule(), fill: tinted ? AnyShapeStyle(Theme.accentGradient) : AnyShapeStyle(Color.clear),
                     lift: false, lineWidth: tinted ? Theme.controlOutline : 0)
    }

    /// A label on the left (86 pt wide) and its control on the right, as in the mockup's cards.
    func labeled(_ title: String) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .frame(width: 86, alignment: .leading)
            self
        }
    }
}

/// Capsule buttons drawn like the icon's shapes. Pressing pushes the button onto its shadow.
struct StickerButtonStyle: ButtonStyle {
    var prominent = false
    var fill: Color?
    @Environment(\.controlSize) private var controlSize
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let large = controlSize == .large
        let fillStyle: AnyShapeStyle = fill.map { AnyShapeStyle($0) }
            ?? (prominent ? AnyShapeStyle(Theme.accentGradient) : AnyShapeStyle(Theme.control))
        return configuration.label
            .font(.system(size: large ? 15 : 14, weight: .black, design: .rounded))
            .foregroundStyle(prominent || fill != nil ? Color.white : Theme.ink)
            .padding(.horizontal, large ? 18 : 16)
            .padding(.vertical, large ? 9 : 8)
            .sticker(in: Capsule(), fill: fillStyle, shadow: pressed ? .zero : Theme.controlShadow, gloss: prominent)
            .offset(x: pressed ? 2 : 0, y: pressed ? 3 : 0)
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(Capsule())
            .animation(reduceMotion ? nil : .snappy(duration: 0.12), value: pressed)
    }
}

/// A round sticker button holding a symbol (Rescan, the DPI arrows, Coffee, theme, Quit).
struct RoundStickerButtonStyle: ButtonStyle {
    var fill: Color = Theme.control
    var glyph: Color = Theme.ink
    var size: CGFloat = 34
    var outline: Color = Theme.line
    var shadowColor: Color = Theme.shadow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        return configuration.label
            .font(.system(size: size * 0.4, weight: .black))
            .foregroundStyle(glyph)
            .frame(width: size, height: size)
            .sticker(in: Circle(), fill: AnyShapeStyle(fill), outline: outline,
                     shadow: pressed ? .zero : Theme.controlShadow, shadowColor: shadowColor)
            .offset(x: pressed ? 2 : 0, y: pressed ? 3 : 0)
            .contentShape(Circle())
            .animation(reduceMotion ? nil : .snappy(duration: 0.12), value: pressed)
    }
}

/// A keycap: the control colour (the icon's blue when selected) with a solid edge straight below,
/// like a key you press down. Used for the icon picker and the DPI levels.
struct KeycapButtonStyle: ButtonStyle {
    var selected = false
    var radius: CGFloat = 12
    var depth: CGFloat = 4
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return configuration.label
            .foregroundStyle(selected ? Color.white : Theme.ink)
            .background {
                ZStack {
                    shape.fill(selected ? AnyShapeStyle(Theme.accentGradient) : AnyShapeStyle(Theme.control))
                    if selected { shape.fill(Theme.sheen) }
                }
            }
            .overlay(shape.stroke(Theme.line, lineWidth: Theme.controlOutline))
            .offset(y: pressed ? depth : 0)
            .background(shape.fill(Theme.depth).offset(y: depth))
            .contentShape(shape)
            .animation(reduceMotion ? nil : .snappy(duration: 0.1), value: pressed)
    }
}

/// A slider drawn like the mockup: an outlined track, the icon's blue as the fill, and a white
/// knob with an outline and a flat shadow. Keyboard arrows step it; VoiceOver can adjust it.
struct StickerSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1
    var step: Double = 0.05
    var label: String
    @FocusState private var focused: Bool

    private func set(_ new: Double) { value = min(range.upperBound, max(range.lowerBound, new)) }

    var body: some View {
        GeometryReader { geo in
            let knob: CGFloat = 26
            let width = geo.size.width
            let fraction = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
            let x = (width - knob) * min(max(fraction, 0), 1)
            ZStack(alignment: .leading) {
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.field)
                    Capsule().fill(Theme.accentGradient).frame(width: x + knob / 2)
                    Capsule().stroke(Theme.line, lineWidth: Theme.controlOutline)
                }
                .frame(height: 14)
                Circle()
                    .fill(Color.white)
                    .frame(width: knob, height: knob)
                    .overlay(Circle().stroke(Theme.line, lineWidth: 3))
                    .background(Circle().fill(Theme.shadow).offset(Theme.controlShadow))
                    .offset(x: x)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let f = min(max((drag.location.x - knob / 2) / max(width - knob, 1), 0), 1)
                value = range.lowerBound + Double(f) * (range.upperBound - range.lowerBound)
            })
        }
        .frame(height: 30)
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) { set(value - step); return .handled }
        .onKeyPress(.rightArrow) { set(value + step); return .handled }
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue("\(Int(((value - range.lowerBound) / (range.upperBound - range.lowerBound)) * 100)) percent")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: set(value + step)
            case .decrement: set(value - step)
            @unknown default: break
            }
        }
    }
}

/// A menu drawn as an outlined pill with a small blue chevron tile, for the Mode pickers.
struct StickerMenu<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let title: (Value) -> String

    var body: some View {
        Menu {
            ForEach(options, id: \.self) { option in
                Button(title(option)) { selection = option }
            }
        } label: {
            HStack {
                Text(title(selection))
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .sticker(in: RoundedRectangle(cornerRadius: 8, style: .continuous),
                             fill: AnyShapeStyle(Theme.accentGradient), lift: false, lineWidth: 2)
            }
            .padding(.leading, 12).padding(.trailing, 6)
            .frame(height: 34)
            .sticker(in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// A text field style: rounded, outlined, with a soft inner shadow along the top.
struct StickerFieldStyle: TextFieldStyle {
    /// SF Mono, for codes such as a hex colour.
    var mono = false

    func _body(configuration: TextField<Self._Label>) -> some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        return configuration
            .textFieldStyle(.plain)
            .font(mono ? .system(size: 14, weight: .bold, design: .monospaced) : .system(size: 15, weight: .heavy, design: .rounded))
            .fontDesign(mono ? .monospaced : .rounded)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 13)
            .frame(height: 38)
            .background(shape.fill(Theme.field))
            .overlay(alignment: .top) {
                shape.stroke(Theme.navyInk.opacity(0.08), lineWidth: 3).offset(y: 2).clipShape(shape)
            }
            .overlay(shape.stroke(Theme.line, lineWidth: Theme.controlOutline))
    }
}

/// Groups glass shapes so they blend together on macOS 26+.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = Theme.gap
    @ViewBuilder var content: Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// A symbol on a tile drawn like a tiny Kursor icon: the blue gradient, the gloss, an outline,
/// a flat shadow and a white glyph.
struct IconTile: View {
    let symbol: String
    var size: CGFloat = 40
    var glyph: CGFloat = 19

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
        Image(systemName: symbol)
            .font(.system(size: glyph, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .sticker(in: shape, fill: AnyShapeStyle(Theme.accentGradient), gloss: true)
            .accessibilityHidden(true)
    }
}

/// A card title: the icon tile, then the title in rounded black type, sentence case.
struct CardHeader: View {
    let title: String
    let symbol: String

    var body: some View {
        HStack(spacing: 12) {
            IconTile(symbol: symbol)
            Text(title)
                .font(.system(size: 19, weight: .black, design: .rounded))
                .foregroundStyle(Theme.ink)
        }
        .padding(.bottom, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Small uppercase caption (PROFILE, MAX 25,600, spec keys).
struct HUDLabel: View {
    let text: String
    var prominent = true

    init(_ text: String, prominent: Bool = true) {
        self.text = text
        self.prominent = prominent
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: prominent ? 12 : 11, weight: .heavy, design: .rounded))
            .tracking(1.6)
            .foregroundStyle(Theme.ink.opacity(0.5))
    }
}

/// A status light: a mint dot when on (coral when off), outlined.
struct StatusLight: View {
    let on: Bool
    var color: Color = Theme.live
    var size: CGFloat = 10

    var body: some View {
        Circle()
            .fill(on ? color : Theme.coral)
            .frame(width: size, height: size)
            .overlay(Circle().stroke(Theme.line, lineWidth: 2))
            .accessibilityHidden(true)
    }
}

/// A small outlined capsule, for capabilities and states.
struct Chip: View {
    let text: String
    var symbol: String?
    var glow: Color?

    var body: some View {
        HStack(spacing: 5) {
            if let glow { Circle().fill(glow).frame(width: 8, height: 8).overlay(Circle().stroke(Theme.line, lineWidth: 1.5)) }
            if let symbol { Image(systemName: symbol).font(.system(size: 10, weight: .bold)) }
            Text(text).font(.system(size: 11, weight: .heavy, design: .rounded))
        }
        .padding(.horizontal, 10).padding(.vertical, 4)
        .foregroundStyle(Theme.ink)
        .background(Capsule().fill(Theme.control))
        .overlay(Capsule().stroke(Theme.line, lineWidth: 2))
    }
}

/// The round sun / moon button: flips between Light and Dark. The one in the sidebar footer
/// changes the dashboard, the one in the menu bar panel changes only the panel. Until it is
/// pressed, each follows the macOS appearance.
struct ThemeButton: View {
    @AppStorage private var theme: String
    @Environment(\.colorScheme) private var scheme
    private let size: CGFloat

    init(key: String = ThemeChoice.key, size: CGFloat = 32) {
        _theme = AppStorage(wrappedValue: "", key)
        self.size = size
    }

    var body: some View {
        Button {
            // No animation: the window switches appearance in one frame, with no flash.
            var t = Transaction(); t.disablesAnimations = true
            withTransaction(t) { theme = scheme == .dark ? "light" : "dark" }
        } label: {
            Image(systemName: scheme == .dark ? "moon.fill" : "sun.max.fill")
        }
        .buttonStyle(RoundStickerButtonStyle(size: size))
        .help("Switch theme")
        .accessibilityLabel("Switch theme")
        .accessibilityValue(scheme == .dark ? "Dark" : "Light")
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
