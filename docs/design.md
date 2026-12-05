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
  Mouse DPI (levels as glass chips; the selected chip is the active level, and a
  sideways scroller of presets below sets it: the centred pill is mint-tinted glass,
  the others clear glass over a colour band), Auto-switch, and actions as glass buttons.
- In a sound style, the Keyboard card shows a live Bass / Mid / Treble meter and a dot
  in the colour the mouse is showing.
- Menu bar panel: profiles as glass pills, device status card, glass buttons.

## Logo

`Resources/icon/AppIcon.svg` is the source; `swift scripts/make-icon.swift` renders it
into `Resources/AppIcon.icns` and `docs/screenshots/app-icon.png`.

- A "K" built from two symbols, "|" and "<": the "|" is a tall white keycap-like bar
  with coral, amber and mint RGB stripes at its foot (the keyboard), and the "<" is a
  mouse pointer's notched arrowhead pointing into it (the mouse). Thick navy (#151A3D)
  outlines, on a bright blue tile (#5B9BFF to #2B4FE6) with a soft top sheen and rim.
- A flat offset shadow and one gloss highlight on the arrow; no fine detail, so the same
  drawing stays crisp from 16 px to 1024 px.
- Style reference: bold, single-object App Store icons (one chunky illustrated object,
  thick outline, saturated gradient tile).

## Menu bar mark

`Sources/KursorApp/MenuBarLogo.swift` draws the same "|<" from the app icon's geometry as
a 14 pt image in colour: the bar red (#FF4D54, the keyboard) and the arrowhead blue
(#4285FF, the mouse); both read on light and dark menu bars. The bar keeps three notches
where the icon has its RGB stripes.
