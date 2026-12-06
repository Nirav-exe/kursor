import AppKit
import SwiftUI

/// Kursor's dark "gaming gear" look: near-black, with the |< logo's red and blue as glowing accents
/// (see docs/design.md).
enum Theme {
    static let mint = Color(hex: 0x9FD9B8)
    static let sky = Color(hex: 0x8EC5EC)
    static let butter = Color(hex: 0xF3D36B)
    static let pink = Color(hex: 0xF2A1B8)

    /// The menu bar mark's two colours: red for the keyboard bar, blue for the pointer.
    static let red = Color(hex: 0xFF4D54)
    static let blue = Color(hex: 0x4285FF)
    /// The accent: active states, selection and glows run from the logo's red to its blue.
    static let accent = blue
    static let accentGradient = LinearGradient(colors: [red, blue], startPoint: .topLeading, endPoint: .bottomTrailing)
    /// Connected / live.
    static let live = Color(hex: 0x4BE08A)

    /// Near-black blue: the dashboard always draws dark, like gaming-gear software.
    static let background = Color(hex: 0x0A0D12)

    /// A light tint, as on nirav-blog's desktop glass (rgba(18, 38, 31, 0.22)): the glows and grid
    /// behind a card show through.
    static let glassTint = Color(hex: 0x141A24).opacity(0.08)

    /// The specular edge from nirav-blog: light catches the top-left and bottom-right corners;
    /// along the sides the logo's red and blue show faintly.
    static let rim = LinearGradient(stops: [
        .init(color: .white.opacity(0.55), location: 0),
        .init(color: red.opacity(0.18), location: 0.22),
        .init(color: blue.opacity(0.14), location: 0.7),
        .init(color: .white.opacity(0.4), location: 1),
    ], startPoint: UnitPoint(x: 0.1, y: 0), endPoint: UnitPoint(x: 0.9, y: 1))

    /// Light inside the glass: brighter at the top, clear in the middle, a little at the bottom.
    static let sheen = LinearGradient(stops: [
        .init(color: .white.opacity(0.12), location: 0),
        .init(color: .white.opacity(0), location: 0.45),
        .init(color: .white.opacity(0.04), location: 1),
    ], startPoint: .top, endPoint: .bottom)

    static let cardRadius: CGFloat = 20
    static let gap: CGFloat = 12
    static let cardPadding: CGFloat = 16
    static let pagePadding: CGFloat = 24
}

/// The page behind the glass: near-black, a red glow top left, a blue glow bottom right,
/// and a faint grid.
struct GlassBackdrop: View {
    var body: some View {
        ZStack {
            Theme.background
            RadialGradient(colors: [Theme.red.opacity(0.24), .clear], center: .topLeading,
                           startRadius: 0, endRadius: 600)
            RadialGradient(colors: [Theme.blue.opacity(0.28), .clear], center: .bottomTrailing,
                           startRadius: 0, endRadius: 680)
            TechGrid()
        }
        .ignoresSafeArea()
    }
}

/// A faint grid of fine lines with a brighter dot at each crossing.
/// Drawn once per size change; nothing animates.
struct TechGrid: View {
    var spacing: CGFloat = 28

    var body: some View {
        Canvas { context, size in
            var lines = Path()
            var x: CGFloat = 0
            while x <= size.width { lines.move(to: CGPoint(x: x, y: 0)); lines.addLine(to: CGPoint(x: x, y: size.height)); x += spacing }
            var y: CGFloat = 0
            while y <= size.height { lines.move(to: CGPoint(x: 0, y: y)); lines.addLine(to: CGPoint(x: size.width, y: y)); y += spacing }
            context.stroke(lines, with: .color(.white.opacity(0.035)), lineWidth: 0.5)
            var dots = Path()
            y = 0
            while y <= size.height {
                x = 0
                while x <= size.width { dots.addEllipse(in: CGRect(x: x - 0.9, y: y - 0.9, width: 1.8, height: 1.8)); x += spacing }
                y += spacing
            }
            context.fill(dots, with: .color(.white.opacity(0.08)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// A glass panel in the given shape, lit like nirav-blog's desktop glass: a light tint, a sheen
    /// from the top, a soft inner glow and a specular rim. Native Liquid Glass on macOS 26+,
    /// frosted material before. Everything here is static: nothing redraws while idle.
    func glassSurface<S: Shape>(in shape: S, tint: Color? = nil, interactive: Bool = false,
                                rimStrength: Double = 1, lift: Bool = true) -> some View {
        baseGlass(in: shape, tint: tint, interactive: interactive)
            .overlay {
                ZStack {
                    shape.fill(Theme.sheen)
                    // Inner glow: a blurred light line kept inside the shape.
                    shape.stroke(Color.white.opacity(0.10), lineWidth: 10).blur(radius: 7)
                    // The gradient goes through a stroke-shaped mask: a gradient *stroke* here made
                    // the split view snap instead of animating when the sidebar opened.
                    Rectangle().fill(Theme.rim)
                        .mask(shape.stroke(Color.white, lineWidth: 1.25))
                        .opacity(rimStrength)
                }
                .clipShape(shape)
                .allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(lift ? 0.42 : 0), radius: 16, y: 12)
    }

    @ViewBuilder
    private func baseGlass<S: Shape>(in shape: S, tint: Color?, interactive: Bool) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            // Clear glass, untinted, as Nirav asked: the page shows straight through. A caller can
            // still pass a tint for a surface that needs one.
            self.glassEffect((tint.map { Glass.clear.tint($0) } ?? Glass.clear).interactive(interactive), in: shape)
        } else {
            fallbackGlass(in: shape, tint: tint)
        }
        #else
        fallbackGlass(in: shape, tint: tint)
        #endif
    }

    private func fallbackGlass<S: Shape>(in shape: S, tint: Color?) -> some View {
        self
            .background((tint ?? Theme.glassTint), in: shape)
            .background(.ultraThinMaterial, in: shape)
    }

    func glassCard() -> some View {
        padding(Theme.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
    }

    /// `.glass` / `.glassProminent` buttons on macOS 26+, bordered before.
    @ViewBuilder
    func glassButton(prominent: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            // .glassProminent drew smaller than its .glass neighbours (no padding), so a selected
            // chip shrank. Glass over a red-to-blue capsule keeps the size and glows instead.
            if prominent {
                self.buttonStyle(.glass).tint(nil).foregroundStyle(.white)
                    .background(Capsule().fill(Theme.accentGradient).shadow(color: Theme.blue.opacity(0.28), radius: 4))
            }
            else { self.buttonStyle(.glass).tint(nil) }
        } else {
            if prominent { self.buttonStyle(.borderedProminent).tint(Theme.accent) } else { self.buttonStyle(.bordered) }
        }
        #else
        if prominent { self.buttonStyle(.borderedProminent) } else { self.buttonStyle(.bordered) }
        #endif
    }
}

extension View {
    /// A capsule of glass: accent-tinted when selected, clear (see-through) otherwise.
    @ViewBuilder
    func glassPill(tinted: Bool) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            self.glassEffect(tinted ? Glass.regular.tint(Theme.accent) : Glass.clear, in: Capsule())
        } else {
            fallbackPill(tinted: tinted)
        }
        #else
        fallbackPill(tinted: tinted)
        #endif
    }

    private func fallbackPill(tinted: Bool) -> some View {
        self
            .background(tinted ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.ultraThinMaterial.opacity(0.6)), in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(tinted ? 0.4 : 0.22), lineWidth: 1))
    }
}

/// Groups glass shapes so they blend and morph together on macOS 26+.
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

/// A card title in the HUD style: the symbol in a small accent tile, then a spaced-out
/// uppercase label.
struct CardHeader: View {
    let title: String
    let symbol: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Theme.accentGradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .shadow(color: Theme.blue.opacity(0.22), radius: 3)
            HUDLabel(title)
        }
        .padding(.bottom, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Small uppercase text with wide letter spacing, for section labels.
struct HUDLabel: View {
    let text: String
    var prominent = true

    init(_ text: String, prominent: Bool = true) {
        self.text = text
        self.prominent = prominent
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: prominent ? 12 : 10, weight: prominent ? .bold : .semibold, design: .monospaced))
            .tracking(prominent ? 1.6 : 1.2)
            .foregroundStyle(prominent ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
    }
}

/// A status light: glowing green when on, a dim ring when off.
struct StatusLight: View {
    let on: Bool
    var color: Color = Theme.live
    var size: CGFloat = 8

    var body: some View {
        Circle()
            .fill(on ? color : Color.secondary.opacity(0.35))
            .frame(width: size, height: size)
            .overlay(Circle().stroke(.white.opacity(on ? 0.5 : 0.15), lineWidth: 0.5))
            .shadow(color: on ? color.opacity(0.5) : .clear, radius: size * 0.5)
            .accessibilityHidden(true)
    }
}

/// A small capsule chip with an optional symbol, for capabilities and states.
struct Chip: View {
    let text: String
    var symbol: String?
    var glow: Color?

    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol).font(.system(size: 10, weight: .semibold)) }
            Text(text).font(.system(size: 11, weight: .medium, design: .monospaced))
        }
        .padding(.horizontal, 9).padding(.vertical, 4)
        .foregroundStyle(glow ?? .primary)
        .background(Capsule().fill((glow ?? .primary).opacity(0.12)))
        .overlay(Capsule().stroke((glow ?? .primary).opacity(0.28), lineWidth: 0.75))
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
