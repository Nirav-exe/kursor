import AppKit
import SwiftUI

/// Colours and sizes borrowed from nirav-blog's phone view (see docs/design.md).
enum Theme {
    static let mint = Color(hex: 0x9FD9B8)
    static let sky = Color(hex: 0x8EC5EC)
    static let butter = Color(hex: 0xF3D36B)
    static let pink = Color(hex: 0xF2A1B8)

    /// Forest green in dark mode, pale sage in light mode.
    static let background = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(hex: 0x12261F) : NSColor(hex: 0xD6E2DA)
    })

    /// The faint tint nirav-blog lays over its glass.
    static let glassTint = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(hex: 0x12261F).withAlphaComponent(0.22) : NSColor.white.withAlphaComponent(0.26)
    })

    static let cardRadius: CGFloat = 22
    static let gap: CGFloat = 14
    static let cardPadding: CGFloat = 16
    static let pagePadding: CGFloat = 24
}

/// The page behind the glass: forest green with soft mint and sky glows.
struct GlassBackdrop: View {
    var body: some View {
        ZStack {
            Theme.background
            RadialGradient(colors: [Theme.mint.opacity(0.35), .clear], center: .topLeading,
                           startRadius: 0, endRadius: 520)
            RadialGradient(colors: [Theme.sky.opacity(0.28), .clear], center: .bottomTrailing,
                           startRadius: 0, endRadius: 560)
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// A glass panel in the given shape. Native Liquid Glass on macOS 26+, frosted material before.
    @ViewBuilder
    func glassSurface<S: Shape>(in shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            self.glassEffect(Glass.regular.tint(tint ?? Theme.glassTint).interactive(interactive), in: shape)
        } else {
            fallbackGlass(in: shape, tint: tint)
        }
        #else
        fallbackGlass(in: shape, tint: tint)
        #endif
    }

    private func fallbackGlass<S: Shape>(in shape: S, tint: Color?) -> some View {
        self
            .background(.ultraThinMaterial, in: shape)
            .background((tint ?? Theme.glassTint), in: shape)
            .overlay(shape.stroke(Color.white.opacity(0.16), lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 15, y: 10)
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
            if prominent { self.buttonStyle(.glassProminent).tint(Theme.mint).foregroundStyle(Color(hex: 0x12261F)) }
            else { self.buttonStyle(.glass).tint(nil) }
        } else {
            if prominent { self.buttonStyle(.borderedProminent) } else { self.buttonStyle(.bordered) }
        }
        #else
        if prominent { self.buttonStyle(.borderedProminent) } else { self.buttonStyle(.bordered) }
        #endif
    }
}

extension View {
    /// A capsule of glass: mint-tinted when selected, clear (see-through) otherwise.
    @ViewBuilder
    func glassPill(tinted: Bool) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            self.glassEffect(tinted ? Glass.regular.tint(Theme.mint) : Glass.clear, in: Capsule())
        } else {
            fallbackPill(tinted: tinted)
        }
        #else
        fallbackPill(tinted: tinted)
        #endif
    }

    private func fallbackPill(tinted: Bool) -> some View {
        self
            .background(tinted ? AnyShapeStyle(Theme.mint) : AnyShapeStyle(.ultraThinMaterial.opacity(0.6)), in: Capsule())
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

/// A card title: SF Symbol plus rounded heading, like nirav-blog's display type.
struct CardHeader: View {
    let title: String
    let symbol: String

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.system(.title3, design: .rounded).weight(.semibold))
            .padding(.bottom, 4)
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
