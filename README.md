# Kursor

One small Mac app for my keyboard and mouse.

## Why I made it

I use an EvoFox Ronin TKL keyboard and a Logitech G502 HERO mouse on a Mac. Each one
wants its own app: EvoFox's software only runs on Windows, and Logitech G HUB is a big
app to keep running just for lighting and DPI. I wanted one lightweight, native Mac app
that controls both, switches them together with one click (a Coding, Gaming or Music
profile), and does things neither vendor app does on a Mac, like making both devices
light up to whatever music is playing. So I built Kursor.

## Supported devices

I built and tested Kursor on my own two devices. It also looks for anything that speaks
the same languages, and marks those **Untested** in the app until someone tries them.

| | Tried on my desk | Should work (untested) |
| --- | --- | --- |
| Keyboards | EvoFox Ronin TKL (wired) | Other keyboards with an Evision controller (USB vendor 320F). Kursor only takes one on after it answers a read-only handshake, so a board that speaks something else is never written to. |
| Mice | Logitech G502 HERO (wired) | Logitech mice that speak HID++ 2.0: other G mice on a cable, mice on a LIGHTSPEED, Bolt, Unifying or Nano receiver, and Logitech mice over Bluetooth. Each mouse gets only the controls it has: DPI for all of them, lighting where the mouse supports it. |
| Any brand | | Keyboards and mice with **Dynamic Lighting** (the HID LampArray standard Windows uses). Kursor sets their colour and brightness, and the music visualiser spreads across their lights by position. These are used when no EvoFox or Logitech device is connected. |

## Features

| | Keyboard (EvoFox Ronin TKL) | Mouse (Logitech G502) |
| --- | --- | --- |
| Lighting | Solid colour, 19 built-in effects incl. wave, brightness, speed **(working)** | Logo and DPI strip: solid, breathing, colour cycle, match keyboard **(working)** |
| Music | Live visualiser from the Mac's audio: equaliser bars with falling notes, pulse or ripples **(working)** | Changes colour with the beat **(working)** |
| Performance | | DPI 100 to 25,600, picked from a scroller of presets, with levels for the DPI button **(working)** |
| Controls | | Button mapping and macros *(later)* |
| Profiles | Coding, Gaming, Music and your own. One click switches both devices; a profile can also switch on by itself when a chosen app comes to the front. Edits save and apply as you make them. |

## Install

**Option 1: download** the latest `Kursor-x.y.z-arm64.zip` from Releases (none published yet), then follow
[Verify a download](SECURITY.md#verify-a-download) and the first-open steps there.

**Option 2: build from source** (no warnings, needs Xcode 16 or later):

```sh
git clone https://github.com/Nirav-exe/kursor.git
cd kursor
make test    # run unit tests
make run     # build, sign and open Kursor.app
```

Requires macOS 15 or later on Apple silicon. The Liquid Glass look needs macOS 26;
on macOS 15 the same screens use frosted glass.

Downloaded releases are all signed with the same certificate, so macOS keeps Kursor's
Input Monitoring permission when you update. A build you make yourself gets a new
signature each time, so after rebuilding you turn Input Monitoring on again
(remove Kursor in System Settings > Privacy & Security > Input Monitoring, add the new
`dist/Kursor.app`, switch it on). If you rebuild often, `scripts/make-signing-cert.sh`
adds a local signing certificate that avoids this; macOS may then ask for your login
password when signing.

## Where to find it

- **Dashboard:** opens when Kursor starts. While it is open, Kursor shows in the Dock and
  in Cmd-Tab like any app. Close the window and Kursor keeps running quietly.
- **Menu bar:** Kursor's "|<" mark (top right), the app icon's K with a red bar and a blue arrow.
  Click it to switch profiles or open the dashboard. On a MacBook with a notch, the icon
  can hide behind the notch when the menu bar is full.
- **Open it again:** opening Kursor.app while it is running brings the dashboard back.

## Privacy, in short

No internet access, no analytics, nothing recorded. Kursor needs macOS Input Monitoring
because both devices put their settings channel on the same USB connection as typing and
clicking; it only reads the replies to its own commands and drops everything else,
keystrokes included. It listens to the Mac's sound only while a Music-style profile is
active, and never records it. Full details: [SECURITY.md](SECURITY.md).

## Architecture

```
Interface   Menu bar  ·  Dashboard window  ·  App watcher (auto-switch)
Core        Profiles  →  Profile store (JSON)
Engines     Sound analyser (Core Audio tap)  →  Mouse colour  ·  Keyboard visualiser
Drivers     Evision keyboards  ·  Logitech mice (HID++ 2.0)  ·  Dynamic Lighting (HID LampArray)
Transport   HID transport (IOKit)  ·  report descriptor parser
```

- `Sources/KursorCore` device protocols, profiles and storage. No UI; unit-tested.
- `Sources/KursorApp` SwiftUI menu bar extra and dashboard window.
- `Sources/kursor-probe` command-line tool for discovering and testing devices.

The keyboard uses an Evision controller; its protocol is documented in
[docs/keyboard-protocol.md](docs/keyboard-protocol.md). The stored-effect commands are
ported from the MIT-licensed [evofox-ronin](https://github.com/sumitraj-saroj/evofox-ronin)
project (see NOTICE); the live per-key commands follow the protocol notes in
[OpenRGB](https://gitlab.com/CalcProgrammer1/OpenRGB) and were confirmed on my keyboard.

Logitech mice speak HID++ 2.0, implemented here from the public documentation in
[libratbag](https://github.com/libratbag/libratbag) and
[Solaar](https://github.com/pwr-Solaar/Solaar). The list of Logitech receivers comes from
Solaar's device list.

Dynamic Lighting follows the LampArray usages in the USB HID Usage Tables (page 0x59) and
Microsoft's Dynamic Lighting device documentation. Each device describes its own reports,
so Kursor reads its report descriptor instead of assuming a layout.

## Probe your devices

```sh
swift run kursor-probe list            # every HID interface on this Mac
swift run kursor-probe g502 info       # HID++ version and feature list
swift run kursor-probe g502 dpi        # current DPI and range
swift run kursor-probe g502 dpi 1600   # set DPI
swift run kursor-probe g502 onboard    # hand control back to the mouse's stored profile
swift run kursor-probe g502 buttons 20 # show which buttons are pressed, for 20 s
swift run kursor-probe keyboard info   # current keyboard lighting
swift run kursor-probe keyboard color 00C8FF
swift run kursor-probe keyboard mode wave
swift run kursor-probe keyboard direct walk  # live per-key test, one column at a time
swift run kursor-probe sound spectrum 20     # keyboard and mouse follow the Mac's audio for 20 s
swift run kursor-probe lamps                 # Dynamic Lighting devices: lamp count and layout
swift run kursor-probe lamps rainbow         # left-to-right rainbow for 10 s, then back to normal
```

If Logitech G HUB is installed, quit it first; it may overwrite Kursor's settings.

## License

MIT. Not affiliated with Logitech, Evision, Amkette (EvoFox) or Microsoft.
