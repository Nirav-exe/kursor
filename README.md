# Kursor

One native macOS menu bar app for your keyboard and mouse. Kursor replaces two
separate vendor dashboards with a single, lightweight app and lets one profile
switch both devices at once.

Supports the **EvoFox Ronin TKL (wired)** keyboard and the **Logitech G502 (wired)** mouse.

## Features

| | Keyboard (EvoFox Ronin TKL) | Mouse (Logitech G502) |
| --- | --- | --- |
| Lighting | Solid colour, 19 built-in effects incl. wave, brightness, speed **(working)** | Logo and DPI strip: solid, breathing, colour cycle, match keyboard **(testing)** |
| Live effects | Music visualiser from your Mac's audio: equaliser bars, pulse or ripples, per key, live **(testing)** | Follows your Mac's audio live when set to Match keyboard **(testing)** |
| Performance | | DPI 100 to 25600 **(working)** |
| Controls | | Button mapping and macros *(planned)* |
| Profiles | Coding, Gaming, Music and your own, switching both devices together from the menu bar |

## Install

**Option 1: download** the latest `Kursor-x.y.z-arm64.zip` from Releases, then follow
[Verify a download](SECURITY.md#verify-a-download) and the first-open steps there.

**Option 2: build from source** (no warnings, needs Xcode 16 or later):

```sh
git clone https://github.com/Nirav-exe/kursor.git
cd kursor
make test    # run unit tests
make run     # build, sign and open Kursor.app
```

Optional, if you rebuild often: `scripts/make-signing-cert.sh` adds a self-signed
"Kursor Local Signing" certificate to your login keychain. `scripts/bundle.sh` then
signs with it instead of ad-hoc, so macOS keeps Kursor's Input Monitoring permission
across rebuilds. It is used only for builds on your Mac. Downloaded releases are all signed
with the same release certificate, so updating keeps the permission.
macOS may ask for your login password each time codesign uses the key; click
"Always Allow" on that prompt to stop it. To remove the certificate:
`security delete-identity -c "Kursor Local Signing"`.

Requires macOS 15 or later on Apple silicon.

## Where to find it

Kursor lives in the menu bar (top right, a keyboard-shaped icon) and has no Dock icon.
On a MacBook with a notch the icon can be hidden behind it when the menu bar is full.
The dashboard window opens when Kursor starts, and again whenever you open Kursor.app
while it is already running.

## Privacy, in short

No internet access, no analytics, nothing recorded. Kursor needs macOS Input Monitoring
because both devices put their settings channel on the same USB interface as typing and
clicking; it only reads the replies to its own commands and drops everything else.
Audio access is asked only when sound-reactive lighting is turned on. Full details:
[SECURITY.md](SECURITY.md).

## Architecture

```
Interface   Menu bar  ·  Dashboard window  ·  App watcher (auto-switch)
Core        Profile manager  →  Profile store (JSON)
Engines     Lighting engine  ←  Sound analyser (Core Audio tap)   ·   Macro engine (event tap)
Drivers     EvoFox driver  →  HID transport (IOHIDManager)  ←  G502 driver (HID++ 2.0)
```

- `Sources/KursorCore` device protocols, profiles and storage. No UI; unit-tested.
- `Sources/KursorApp` SwiftUI menu bar extra and dashboard window.
- `Sources/kursor-probe` command-line tool for discovering and testing devices.

The keyboard uses an Evision controller; its protocol is documented in
[docs/keyboard-protocol.md](docs/keyboard-protocol.md), ported from the MIT-licensed
[evofox-ronin](https://github.com/sumitraj-saroj/evofox-ronin) project (see NOTICE).

The G502 speaks Logitech's HID++ 2.0 protocol, implemented here from the public
documentation in [libratbag](https://github.com/libratbag/libratbag) and
[Solaar](https://github.com/pwr-Solaar/Solaar).

## Probe your devices

```sh
swift run kursor-probe list            # every HID interface on this Mac
swift run kursor-probe g502 info       # HID++ version and feature list
swift run kursor-probe g502 dpi        # current DPI and range
swift run kursor-probe g502 dpi 1600   # set DPI
swift run kursor-probe g502 onboard    # hand control back to the mouse's stored profile
swift run kursor-probe keyboard info   # current keyboard lighting
swift run kursor-probe keyboard color 00C8FF
swift run kursor-probe keyboard mode wave
swift run kursor-probe keyboard direct walk  # live per-key test, one column at a time
swift run kursor-probe sound spectrum 20     # keyboard and mouse follow the Mac's audio for 20 s
```

If Logitech G HUB is installed, quit it first; it may overwrite Kursor's settings.

## License

MIT. Not affiliated with Logitech or Amkette (EvoFox).
