import AppKit
import SwiftUI

/// Kursor's "deep blue glass" look, taken from the app icon (Resources/icon/AppIcon.svg): a deep
/// navy page with one soft glow of the icon's blue, clear Liquid Glass cards with a white rim, the
/// icon's blue gradient for everything active, and its three keycap stripes (coral, amber, mint)
/// kept for status only. See docs/design.md. Every colour lives here, so a different theme is a
/// change to this enum alone.
enum Theme {
    // The icon's tile: a blue gradient from top left to bottom right.
    static let logoLight = Color(hex: 0x5B9BFF)
    static let logoDeep = Color(hex: 0x2B4FE6)
    /// The icon's dark outline colour and the page's deepest navy.
    static let navy = Color(hex: 0x0B1240)
    static let navyLight = Color(hex: 0x151A3D)

    // The icon's keycap stripes, used sparingly: status, never decoration.
    /// Warnings and destructive actions (Quit, Delete, errors).
    static let coral = Color(hex: 0xFF6B4A)
    /// "Untested", and things that need a look.
    static let amber = Color(hex: 0xFFC23D)
    /// Connected and live.
    static let mint = Color(hex: 0x35D49A)

    /// Older names, kept so every view reads the same tokens.
    static let blue = logoLight
    static let live = mint

    /// The accent: selection, the ACTIVE pill, primary buttons and card tiles.
    static let accent = logoLight
    static let accentGradient = LinearGradient(colors: [logoLight, logoDeep], startPoint: .topLeading, endPoint: .bottomTrailing)

    /// Secondary text: a light blue-grey that sits well on navy.
    static let textSecondary = Color(hex: 0xAFC0E8).opacity(0.7)

    /// The page colour behind everything.
    static let background = navy

    /// Only the pre-macOS 26 frosted fallback uses a tint; Liquid Glass stays clear.
    static let glassTint = navyLight.opacity(0.10)

    /// The icon's white rim (22%), brighter where light catches the top left, fainter along the
    /// sides, with a little light again at the bottom right.
    static let rim = LinearGradient(stops: [
        .init(color: .white.opacity(0.55), location: 0),
        .init(color: .white.opacity(0.16), location: 0.35),
        .init(color: .white.opacity(0.10), location: 0.7),
        .init(color: .white.opacity(0.28), location: 1),
    ], startPoint: UnitPoint(x: 0.1, y: 0), endPoint: UnitPoint(x: 0.9, y: 1))

    /// Light inside the glass, like the icon's top sheen: brighter at the top, clear by the middle.
    static let sheen = LinearGradient(stops: [
        .init(color: .white.opacity(0.12), location: 0),
        .init(color: .white.opacity(0), location: 0.45),
        .init(color: .white.opacity(0.03), location: 1),
    ], startPoint: .top, endPoint: .bottom)

    static let cardRadius: CGFloat = 20
    static let gap: CGFloat = 12
    static let cardPadding: CGFloat = 16
    static let pagePadding: CGFloat = 24
}

/// The page behind the glass: deep navy, one soft glow of the icon's blue, and a faint grid.
struct GlassBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.navyLight, Theme.navy], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Theme.logoDeep.opacity(0.38), Theme.logoLight.opacity(0.08), .clear],
                           center: UnitPoint(x: 0.85, y: 0.05), startRadius: 0, endRadius: 720)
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
            context.stroke(lines, with: .color(.white.opacity(0.022)), lineWidth: 0.5)
            var dots = Path()
            y = 0
            while y <= size.height {
                x = 0
                while x <= size.width { dots.addEllipse(in: CGRect(x: x - 0.8, y: y - 0.8, width: 1.6, height: 1.6)); x += spacing }
                y += spacing
            }
            context.fill(dots, with: .color(.white.opacity(0.05)))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A symbol on a tile drawn like a tiny Kursor icon: the blue gradient, a sheen across the top
/// and a thin white rim.
struct IconTile: View {
    let symbol: String
    var size: CGFloat = 24
    var glyph: CGFloat = 12

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
        Image(systemName: symbol)
            .font(.system(size: glyph, weight: .bold))
            .foregroundStyle(.white)
            .shadow(color: Theme.navy.opacity(0.35), radius: 0.5, y: 0.5)
            .frame(width: size, height: size)
            .background {
                shape.fill(Theme.accentGradient)
                shape.fill(LinearGradient(stops: [.init(color: .white.opacity(0.28), location: 0),
                                                  .init(color: .white.opacity(0), location: 0.5)],
                                          startPoint: .top, endPoint: .bottom))
            }
            .overlay(shape.strokeBorder(.white.opacity(0.28), lineWidth: 0.75))
            .shadow(color: Theme.logoDeep.opacity(0.35), radius: size * 0.15, y: size * 0.06)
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
            // chip shrank. Glass over a blue gradient capsule keeps the size and glows instead.
            if prominent {
                self.buttonStyle(.glass).tint(nil).foregroundStyle(.white)
                    .background(Capsule().fill(Theme.accentGradient).shadow(color: Theme.logoDeep.opacity(0.35), radius: 4))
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
            IconTile(symbol: symbol)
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

/// A status light: glowing mint when on, a dim ring when off.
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
