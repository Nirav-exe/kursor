# Kursor design: stickers from the app icon, in Light and Dark

Kursor's interface is its icon turned into controls: chunky "stickers" (cards, keycaps, menus,
chips, round buttons) with thick outlines and flat offset shadows like the icon's "|" and "<",
the icon's blue gradient for everything selected, and its three keycap stripes (coral, amber,
mint) for status. Type is SF Pro Rounded (black and heavy weights); every number (DPI, hex) is
SF Mono. Mockups: `docs/design/logo-style-light.png`, `logo-style-dark.png` and
`logo-style-themes.html` (both themes as CSS variables).

## Two themes

Light (white) and Dark (black) come from the same views. Every colour that differs is a dynamic
token in `Theme` (`GlassTheme.swift`), built with `Theme.adaptive(light, dark)`, an `NSColor`
that resolves against the window's appearance. The dashboard and the menu bar panel each keep
their own choice (`"light"`, `"dark"`, or empty to follow macOS), flipped by the round sun / moon
button in each (tooltip "Switch theme") with animations off, so the window changes in one frame:

- Dashboard and colour wheel popover: `@AppStorage("theme")`, applied with `.kursorTheme()` (a
  `preferredColorScheme`).
- Menu bar panel: `@AppStorage("menuBarTheme")`, applied with `.menuBarTheme()`, which sets the
  panel window's `appearance`, because macOS ignores `preferredColorScheme` in a menu bar panel.

| Token | Light | Dark | Used for |
| --- | --- | --- | --- |
| `page` | `#F4F6FB` | `#0B0D14` | the page behind the cards |
| `pageDot` | navy 7 % | white 6 % | 24 pt dot grid on the page |
| `watermark` | navy | white | the "\|<" watermark, bottom right: shapes at 6 %, stripes at 25 % |
| `sidebar` / `sidebarText` / `sidebarIcon` | `#E9EEF8` / navy / `#2B4FE6` | `#11141F` / `#DDE5FF` / `#8FB4FF` | sidebar |
| `cardGradient` | `#FFFFFF` to `#EEF2FF` | `#1B2040` to `#151933` | card bodies (Liquid Glass behind them on macOS 26) |
| `line` | `#151A3D` | `#05060B` | every outline: 3 pt on cards, 2.5 pt on controls |
| `shadow` | navy 22 % | black 75 % | flat shadows, no blur: cards (5, 7), controls (3, 4) |
| `control` | white | `#232A4D` | keycaps, menus, chips, buttons |
| `field` | white | `#121630` | text fields and slider tracks |
| `depth` | navy | `#05060B` | the solid edge under a keycap |
| `ink` / `inkSecondary` | navy / navy 60 % | white / `#AFC0E8` 75 % | text |
| `gloss` | white 95 % | white 6 % | the gloss streak along a card's top left |
| `innerHighlight` | none | white 8 % | 1 pt highlight inside a card's top edge |
| `okText` | `#16A06C` | `#35D49A` | "On" for Input Monitoring |

Fixed in both themes: the icon's blues `#5B9BFF` to `#2B4FE6` (`accentGradient`: selected
keycaps, the slider fill, menu chevrons, icon tiles, the header's ACTIVE pill), coral `#FF6B4A`
(Quit, Delete Profile, errors), amber `#FFC23D` (Untested), mint `#35D49A` (connected, the
sidebar's ACTIVE pill), the coffee yellow `#FFDD00`, and the selected sidebar row, which is
always a white keycap with navy text.

Sizes: cards `cornerRadius 26`, gap 18, card padding 18, page padding 26.

## Parts (all in `GlassTheme.swift`)

- `glassSurface` / `glassCard`: a card. `sticker`: any solid sticker shape.
- `StickerButtonStyle` (capsules; `prominent` is blue, `fill:` for coral), `RoundStickerButtonStyle`
  (Rescan, DPI arrows, coffee, theme, ⏻), `KeycapButtonStyle` (icon picker, DPI levels, menu bar
  profiles: presses down onto its depth).
- `StickerSlider` (arrow keys and VoiceOver adjust it), `StickerMenu` (Mode pickers),
  `StickerFieldStyle` (name and hex fields; `mono:` for SF Mono).
- `IconTile` (a tiny app icon), `CardHeader` (40 pt tile and 19 pt title), `HUDLabel`,
  `StatusLight`, `Chip`, `ThemeButton`, `KeycapStripes`, `LogoWatermark`, `TechGrid`.

Rules kept from earlier work: solid strokes only (masks are fine), because a gradient stroke made
the split view snap instead of animating when the sidebar opened; no `.frame(minWidth:)` on the
split view (the sidebar, min 220, and the detail, min 560, carry their own); presses move a
control onto its shadow and respect Reduce Motion.

## Layout

- Sidebar: PROFILES and KURSOR headers, bold rows with blue icons; the selected row is a white
  keycap with the coral, amber and mint stripe down its left edge and a mint ACTIVE pill on the
  active profile. Footer: yellow coffee, sun / moon theme, coral ⏻ (asks first).
- Profile page: a header card (58 pt tile, 34 pt name, the blue ACTIVE pill with the three stripes
  along its foot, Keyboard and Mouse status chips, the live DPI, Scan again), then Name & icon
  (field and keycap icons), Keyboard and Mouse lighting side by side (label column on the left:
  Mode menu, Colour swatch, Brightness slider), Mouse DPI (keycap levels with SF Mono numbers,
  "MAX 25,600", a sideways preset scroller on an outlined track with the stripes along its foot,
  the current value in a blue capsule), Auto-switch, then a coral Delete Profile and SAVED.
- Colours are picked in an in-app colour wheel popover: outlined wheel, sticker slider, outlined
  presets, an SF Mono hex field.
- In a sound style, the Keyboard card shows a live Bass / Mid / Treble meter (coral, amber, mint).
- Devices page: one card per device. A blue tile with the device's symbol and its current light
  colour as a dot (grey-blue when disconnected), the name, a connection pill, a spec grid and
  capability chips. Below: Scan again, the last scan time and the Input Monitoring light. Device
  facts are collected in `AppModel.refreshDevices`, never per redraw.
- Settings page: the same cards, one for Updates (version, status, Check now) and one for the macOS permissions.
- Menu bar panel: the page and dot grid (no logo or watermark), profiles as keycaps, the devices card, Open Dashboard,
  coffee, ⏻, and the theme button by the title.

Screenshots (2x): `docs/screenshots/dashboard-light.png`, `dashboard-dark.png`,
`devices-light.png`, `devices-dark.png`, `colour-wheel.png`.

## Logo

`Resources/icon/AppIcon.svg` is the source; `swift scripts/make-icon.swift` renders it
into `Resources/AppIcon.icns` and `docs/screenshots/app-icon.png`. Kursor Dev has the same
artwork on an orange tile with a DEV badge: `swift scripts/make-icon.swift --dev`.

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
a one-colour template image, a 12 pt mark in a 16 pt frame. macOS tints it like the system
icons: white on a dark menu bar, black on a light one. The bar keeps three notches
where the icon has its RGB stripes.
