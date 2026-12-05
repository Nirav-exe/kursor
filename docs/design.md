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

The mark is a **K monogram**, a sibling of the "N" favicon in nirav-blog
(`static/favicon.svg`): a butter `#F3D36B` rounded tile with a thick navy
`#1C2340` rim and a bold, flat, geometric navy K. It is drawn in the favicon's
64-unit grid: the tile is the full 64 units (radius 16), the rim 4 units, and
the K fills the N's box (x 18–46, y 17–47) with an 8-unit stem, diagonals about
10 units wide and flat horizontal cuts. Everything is built from straight path
segments in `scripts/make-icon.swift` (no fonts), so it renders the same on
every Mac.

- App icon: the tile is 824 px centred in 1024 with a soft drop shadow, plus a
  Liquid Glass finish: a slight top-to-bottom gradient on the butter face and
  navy rim, a bright sheen across the top fading out in a gentle curve, a fine
  specular rim just inside the navy border (brightest top-left), a soft warm
  inner shadow at the bottom.
- The K is its own piece of navy Liquid Glass lying on the tile: still clearly
  navy, lightening toward the top like a lens, with a soft inner glow, a
  specular band across its upper part inset to follow the letter's shape, a
  crisp light rim along the top and left edges, a darker refraction edge along
  the bottom and right, and a soft warm shadow beneath it.
- Signature touch, for Kursor's RGB lighting: an **RGB underglow**. A soft
  rainbow (red, orange, yellow, green, cyan, blue, violet, running diagonally
  across the letter) glows out from under the glass K onto the butter tile like
  the light under a backlit keycap, strongest below the letter's lower edges
  and gone within about 40 px at 1024. The same rainbow shows faintly as a thin
  prismatic band along the K's lower inner edge, as if the light passes
  through the glass. It is an accent: the K stays navy and the tile butter.
- At 16 and 32 px the tile and K are flat (no glass or underglow), snapped to whole pixels
  with at least a 1 px rim, so it stays crisp.
- Menu bar: `Resources/MenuBarIcon.png` / `MenuBarIcon@2x.png` (18 pt), the same
  K in black on transparent, for use as a template image.
- Regenerate everything with `swift scripts/make-icon.swift` from the repo root.
