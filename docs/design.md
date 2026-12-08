# Kursor design: deep blue glass, from the app icon

Kursor's dashboard always draws dark, in the colours of its own icon: a deep navy page with one
soft glow of the icon's blue, clear Liquid Glass cards with a white rim, and the icon's blue
gradient for everything active. The icon's three keycap stripes (coral, amber, mint) are kept
for status only. Cards are native Liquid Glass (SwiftUI `glassEffect` with `Glass.clear`,
`GlassEffectContainer`, `.glass` buttons) on macOS 26 and later, untinted; on macOS 15 they
fall back to `.ultraThinMaterial`. Every colour is a token in `Theme`, so another theme is a
change to that one enum.

## Tokens (`Theme` in `GlassTheme.swift`)

| Token | Value | Used for |
| --- | --- | --- |
| `Theme.navy` / `Theme.navyLight` | `#0B1240` / `#151A3D` | the page: a navy gradient, light at the top (`GlassBackdrop`) |
| glow | `#2B4FE6` at 38 % fading through `#5B9BFF` at 8 %, top right | the one soft glow on the page; no second glow |
| `TechGrid` | 28 pt grid, white 2.2 % lines, 5 % dots | a faint grid over the page; drawn once, never animated |
| `Theme.logoLight` / `Theme.logoDeep` | `#5B9BFF` / `#2B4FE6` | the icon's tile colours |
| `Theme.accent` / `Theme.accentGradient` | `#5B9BFF`; light to deep blue, top left to bottom right | selected sidebar row, selected chips, primary buttons, the ACTIVE pill, card tiles, the DPI band |
| `Theme.mint` (`Theme.live`) | `#35D49A` | connected and live status lights, Treble bar |
| `Theme.amber` | `#FFC23D` | Untested tags, things to check, Mid bar |
| `Theme.coral` | `#FF6B4A` | warnings and destructive actions (⏻ Quit), errors, Bass bar |
| `Theme.textSecondary` | `#AFC0E8` at 70 % | secondary text on the dashboard (text is white) |
| `Theme.rim` | white 55 % top left, 10 to 16 % along the sides, 28 % bottom right | 1.25 pt rim on every glass surface, like the icon's white rim; no colour in it |
| `Theme.sheen` | white 12 % at the top, clear by 45 %, 3 % at the bottom | light inside the glass, like the icon's top sheen |
| `IconTile` | blue gradient, top sheen 28 %, white rim 28 %, white glyph | card-header and profile icons drawn as tiny app icons |
| Type | SF Pro Rounded for titles; SF Mono for HUD labels (uppercase, tracking 1.2 to 1.6) and every number or ID | |
| Shape | cards `cornerRadius 20`, capsules for chips and buttons | |
| Spacing | gap 12, card padding 16, page padding 24 | |

Glows stay subtle: status lights, the ACTIVE pill, selected chips and tiles use shadows of
radius 3 to 6 at 20 to 50 % opacity.

The rim is a gradient drawn through a stroke-shaped mask, not a gradient stroke: a gradient
stroke made the split view snap instead of animating when the sidebar opened. For the same
reason the window has no `.frame(minWidth:)` on the split view; the sidebar (min 220) and the
detail column (min 560) carry their own minimums.

Selected buttons are `.glass` over a blue gradient capsule, not `.glassProminent`, which drew
smaller than its neighbours.

## Layout

- Profile page: a header strip (profile icon tile, name, a glowing ACTIVE pill, a status light
  per device, the mouse's live DPI readout, Scan again), then cards with HUD headers: Name &
  icon, Keyboard, Mouse lighting, Mouse DPI (levels as glass chips, a sideways preset scroller
  over a blue band), Auto-switch, and the actions.
- Colours are picked in an in-app colour wheel (a popover), not the macOS Colors window.
- In a sound style, the Keyboard card shows a live Bass / Mid / Treble meter (coral, amber, mint,
  the icon's stripes).
- Devices page: one large card per device. A grid panel with the device's symbol glowing in its
  current light colour (dim when disconnected), the name, a connection pill (Connected · USB,
  Receiver or Bluetooth, or Not connected), a spec grid (protocol, USB ID, profile, DPI, lighting)
  and capability chips. A disconnected card shows a hint and the supported families. Below: a bar
  with Scan again, the last scan time and an Input Monitoring status light. Device facts are
  collected in `AppModel.refreshDevices`, never per redraw.
- Sidebar: the native sidebar, laid out like Apple Music's: small icons in the logo's blue, the
  selected row in the accent, a quiet Active badge. At the bottom: a yellow Buy Me a Coffee button
  and the coral ⏻ Quit button (asks first).
- Privacy page: the same cards, with icons in tinted rounded tiles.
- Menu bar panel: profile buttons in the accent, Open Dashboard, coffee and ⏻ Quit Kursor.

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
