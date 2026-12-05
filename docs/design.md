# Kursor design: Liquid Glass

Kursor's dashboard and menu bar panel use Apple's native Liquid Glass (SwiftUI
`glassEffect`, `GlassEffectContainer`, `.glass` / `.glassProminent` buttons) on
macOS 26 and later. On macOS 15 the same views fall back to `.ultraThinMaterial`
with a thin light rim. The look borrows the tokens of the phone view in
nirav-blog (`static/css/main.css`), so both feel like one family.

## Tokens taken from nirav-blog

| Token | nirav-blog | Kursor (`Theme` in `GlassTheme.swift`) |
| --- | --- | --- |
| Background, dark | `--bg: #12261f` (forest green) | `Theme.background` dark |
| Background, light | `#d6e2da` | `Theme.background` light |
| Text | `--fg: #f1ecda` cream / `#14201b` | system primary (adapts) |
| Accent | `--mint: #9fd9b8` | `Theme.mint`, the app tint |
| Second accents | `--sky: #8ec5ec`, `--butter: #f3d36b`, `--pink: #f2a1b8` | `Theme.sky`, `Theme.butter`, `Theme.pink` (background glows, focus) |
| Glass tint | `rgba(18, 38, 31, 0.22)` dark, `rgba(255,255,255,0.26)` light | `Theme.glassTint` |
| Rim | 1 px, `rgba(241, 236, 218, 0.16)`, specular top-left | system glass rim; fallback 1 px white 16 % stroke |
| Shape | pills, `border-radius: 999px` | `Capsule()` for chips and buttons; cards `cornerRadius 22` |
| Shadow | `0 10px 30px rgba(0,0,0,.35)` | system glass; fallback `shadow(radius 15, y 10, 35 %)` |
| Spacing | 6 / 14 / 16 / 24 px | `Theme.gap` 14, card padding 16, page padding 24 |
| Type | Bricolage Grotesque, Courier Prime labels | SF Pro Rounded for titles, SF Mono for small labels |

## Layout

- Detail pane: a forest-green backdrop with soft mint and sky glows, so the glass
  has something to bend.
- Top: a glass pill per device with a green or grey dot and its status.
- Cards: Keyboard (live colour swatch, mode, colour, brightness), Mouse lighting,
  Mouse DPI (levels as glass chips; the selected chip is the active level and
  the stepper below edits it), Auto-switch, and actions as glass buttons.
- Menu bar panel: profiles as glass pills, device status card, glass buttons.

## Logo

The mark is a **K monogram** whose leg is a cursor pointer clicking into the
crotch of the K: a bold stem and arm in one piece, and a mint pointer (straight
lower edge, one wing, tail cut flat on the baseline) standing in for the leg.
It is built from paths in `scripts/make-icon.swift` (no fonts), so it renders
the same on every Mac.

- App icon: 824 px rounded square (radius 185) centred in 1024, forest green
  `#12261F` with mint (top-left) and sky (bottom-right) glows. The K is light
  Liquid Glass: translucent cream, a fine specular rim bright at the top-left,
  a soft sky-tinted refraction along the lower-right inner edge, and a soft
  shadow cast only outside the glyph. The pointer is mint glass.
- Below 64 px the K is near-solid cream, the pointer solid mint and joined to
  the K, with no rim or refraction, so it stays a clear K at 16 and 32 px.
- Menu bar: `Resources/MenuBarIcon.png` / `MenuBarIcon@2x.png` (18 pt), the
  joined monogram in black on transparent, for use as a template image.
- Regenerate everything with `swift scripts/make-icon.swift` from the repo root.
