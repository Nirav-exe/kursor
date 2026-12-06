# Kursor design: dark gaming gear, on Liquid Glass

Kursor's dashboard always draws dark, like the software that comes with gaming mice and
keyboards. Cards are native Liquid Glass (SwiftUI `glassEffect`, `GlassEffectContainer`,
`.glass` buttons) on macOS 26 and later, tinted dark; on macOS 15 they fall back to
`.ultraThinMaterial`. The accents come from the |< logo: red for the keyboard, blue for the
mouse, and a red-to-blue gradient for active and selected states.

## Tokens (`Theme` in `GlassTheme.swift`)

| Token | Value | Used for |
| --- | --- | --- |
| `Theme.background` | `#0A0D12` near-black blue | the page, with a red glow top left and a blue glow bottom right |
| `TechGrid` | 28 pt grid, white 3.5 % lines, 8 % dots | faint grid over the page (and inside device cards); drawn once, never animated |
| `Theme.red` / `Theme.blue` | `#FF4D54` / `#4285FF` | keyboard / mouse accents, glows |
| `Theme.accentGradient` | red to blue, top left to bottom right | selected chips and buttons, the Active pill, card-header tiles |
| `Theme.live` | `#4BE08A` | glowing status lights (connected, permission on) |
| `Theme.rim` | white 55 % top left, faint red and blue along the sides, white 40 % bottom right | 1.25 pt specular rim on every glass surface, as on nirav-blog's desktop glass |
| `Theme.sheen` | white 12 % at the top, clear by 45 %, 4 % at the bottom | light inside the glass |
| `Theme.glassTint` | `#141A24` at 20 % | light tint, so the glows and grid show through (nirav-blog uses 22 %) |
| Type | SF Pro Rounded for titles; SF Mono for HUD labels (uppercase, tracking 1.2 to 1.6) and every number or ID | |
| Shape | cards `cornerRadius 20`, capsules for chips and buttons | |
| Spacing | gap 12, card padding 16, page padding 24 | |

Glows are kept subtle: status lights, the ACTIVE pill, selected chips and device icons use
shadows of radius 3 to 6 at 20 to 50 % opacity.

The rim is a gradient drawn through a stroke-shaped mask, not a gradient stroke: a gradient
stroke made the split view snap instead of animating when the sidebar opened. For the same
reason the window has no `.frame(minWidth:)` on the split view; the sidebar (min 220) and the
detail column (min 560) carry their own minimums.

Selected buttons are `.glass` over a red-to-blue capsule, not `.glassProminent`, which drew
smaller than its neighbours.

## Layout

- Profile page: a header strip (profile icon in a gradient tile, name, a glowing ACTIVE pill,
  a status light per device, the mouse's live DPI readout, Scan again), then cards with HUD
  headers: Name & icon, Keyboard, Mouse lighting, Mouse DPI (levels as glass chips, a sideways
  preset scroller over a red-to-blue band), Auto-switch, and the actions.
- In a sound style, the Keyboard card shows a live Bass / Mid / Treble meter (red, violet, blue).
- Devices page: one large card per device. A grid panel with the device's symbol glowing in its
  current light colour (dim when disconnected), the name, a connection pill (Connected · USB,
  Receiver or Bluetooth, or Not connected), a spec grid (protocol, USB ID, profile, DPI, lighting)
  and capability chips. A disconnected card shows a hint and the supported families. Below: a bar
  with Scan again, the last scan time and an Input Monitoring status light. Device facts are
  collected in `AppModel.refreshDevices`, never per redraw.
- Sidebar: dark, over the same backdrop, with HUD section headers (PROFILES, KURSOR); the
  selected row paints its own red-to-blue capsule (the sidebar ignores `listRowBackground`), and
  the active profile carries a compact ACTIVE pill.
- Privacy page: the same cards, with icons in tinted rounded tiles.
- Menu bar panel: unchanged layout, accent tint and glowing status lights.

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
