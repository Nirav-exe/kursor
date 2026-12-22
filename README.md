<p align="center">
  <img src="docs/screenshots/app-icon.png" alt="Kursor's app icon: a K made of a keycap bar and a mouse pointer" width="140">
</p>

# ⌨️ Kursor · Keyboard and Mouse App for Mac

A small, native **macOS menu bar app** that controls your keyboard and mouse together: lighting, music-reactive RGB, DPI and one-click profiles, built with **Swift, SwiftUI and IOKit**.

It works with **Logitech mice** and **keyboards with an Evision controller**, plus any brand's **Dynamic Lighting** devices, like my own **Logitech G502 HERO** and **EvoFox Ronin TKL**. One Coding, Gaming or Music profile switches both devices at once, so you don't need Logitech G HUB and a vendor app that only runs on Windows.

**Status:** version 1.0.5 is out. [Download it](https://github.com/Nirav-exe/Kursor/releases/latest) or build it from source. New in 1.0.5: auto-switch keeps a profile you pick by hand, works as soon as you turn it on, and goes back to your previous profile when you leave the app. The full privacy notes are [below](#privacy-and-security).

I built this project because **I didn't want to open two separate vendor apps** for my mouse and keyboard. Now one small app does both.

## What is USB HID?

<a href="https://developer.apple.com/documentation/iokit"><img src="https://img.shields.io/badge/IOKit_HID-0A0D12?style=for-the-badge&logo=apple&logoColor=white" alt="IOKit HID"></a>

**HID (Human Interface Device)** is the USB standard that keyboards, mice and game controllers use. You don't install a driver for it, because every computer already speaks it:

- **Interfaces**: one device shows up as several interfaces, for example one for typing and one for settings
- **Reports**: small packets of bytes going each way, like "key pressed" or "set this colour"
- **Vendor commands**: each brand puts its own settings language on top, so Logitech and EvoFox speak completely different "dialects"
- **Report descriptors**: a device can describe its own reports, which is how newer standards like Dynamic Lighting work for any brand

On a Mac you reach all of this through Apple's **IOKit** framework, straight from Swift.

### What this project uses

Kursor speaks three device languages, each in its own driver:

| Device language | Used for | How Kursor talks to it |
| --- | --- | --- |
| **Evision** | EvoFox and other Evision keyboards | Writes stored effects in small, checked chunks; uses the live mode for the music visualiser |
| **Logitech HID++ 2.0** | Logitech mice, wired, receiver or Bluetooth | Asks the mouse which features it has (DPI, lighting, name), then only uses those |
| **HID LampArray** | Any brand's Dynamic Lighting devices | Reads the device's report descriptor, then maps each lamp's position onto the visualiser |

The keyboard protocol is written up in [docs/keyboard-protocol.md](docs/keyboard-protocol.md).

## Features

- **One click, both devices.** Coding, Gaming and Music profiles, plus any you make. A profile holds the keyboard's lighting, the mouse's lighting and the mouse's DPI levels, and switching one changes both devices at once. Edits save and apply as you make them.
- **Profiles that switch themselves.** Give a profile an app, like Xcode or a game, and Kursor switches to it when that app comes to the front.
- **Lights that follow the music.** Kursor listens to whatever the Mac is playing and turns it into bass, mid and treble. The keyboard becomes an equaliser with falling notes, a pulse or ripples across the keys, and the mouse changes colour with the beat. Nothing is recorded.
- **Keyboard lighting.** A solid colour from an in-app colour wheel, or any of the keyboard's 19 built-in effects (wave, ripples, rain, fireworks and more), with brightness and speed.
- **Mouse lighting and DPI.** The G502's logo and DPI strip can be solid, breathing, colour cycle or match the keyboard. DPI goes from 100 to 25,600, picked from a scroller of presets, with your own levels for the mouse's DPI button.
- **An update check you can see.** The Settings page shows your version and asks GitHub whether a newer one is out, when you open the page or press **Check now**. Download only opens the release page in your browser; nothing installs by itself.
- **A Settings page with the two switches Kursor needs.** It shows whether Input Monitoring is on, and opens Input Monitoring or Screen & System Audio Recording in System Settings with one click.
- **A Devices page that tells you what's going on.** Each device shows how it's connected (USB, receiver or Bluetooth), the protocol it speaks, its USB ID, what it can do and whether Kursor can reach it.
- **Lives in the menu bar.** Switch profiles from the menu bar without opening anything. The ⏻ button asks first, then quits Kursor completely, with nothing left running.

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/dashboard-dark.png" alt="Kursor's dashboard in the Dark theme, sticker style with thick navy outlines and keycap buttons: profiles in the sidebar and cards for keyboard lighting, mouse lighting and mouse DPI"></td>
    <td width="50%"><img src="docs/screenshots/devices-dark.png" alt="Devices page in the Dark theme, with a card for the keyboard and one for the mouse"></td>
  </tr>
  <tr>
    <td align="center"><sub>Dashboard: profiles, lighting and DPI in one window</sub></td>
    <td align="center"><sub>Devices: connection, protocol and capabilities at a glance</sub></td>
  </tr>
</table>

## Supported devices

| | Also works with |
| --- | --- |
| **Logitech mice** | Any mouse that speaks HID++ 2.0: on a cable, on a LIGHTSPEED, Bolt, Unifying or Nano receiver, or over Bluetooth. DPI on all of them, lighting where the mouse has it. |
| **Keyboards with an Evision controller** | USB vendor 320F, like EvoFox. Kursor uses one only after it answers a read-only handshake, so a board that speaks something else is never written to. |
| **Any brand's Dynamic Lighting devices** | Keyboards and mice with HID LampArray, the standard Windows uses. Kursor sets their colour and brightness, and the music visualiser spreads across their lights by position. |

**My setup:** Logitech G502 HERO and EvoFox Ronin TKL, both tried on my desk.

<sub>Logitech keyboards aren't supported yet: they speak HID++ too, but Kursor skips them.
Devices other than my two show as <b>Untested</b> in the app until someone confirms them.
Have one? I'd love to hear whether it works.</sub>

## Tech stack

| Part | What's used |
| --- | --- |
| App | Swift 6, SwiftUI and AppKit, built with Swift Package Manager |
| Hardware | IOKit HID, Logitech HID++ 2.0, HID LampArray, report descriptor parsing |
| Sound | Core Audio process tap and FFT band analysis (bass, mid, treble) |
| Storage | One JSON file: `~/Library/Application Support/Kursor/profiles.json` |
| Quality | XCTest (109 tests), GitHub Actions CI, hardened runtime, pinned actions |
| Releases | Signed with Kursor's own release certificate, with a SHA-256 checksum in every release's notes |

## How it works

**Using it, step by step**

1. **Open Kursor.** The first time, macOS asks for **Input Monitoring** (see [Privacy](#privacy-and-security)).
2. **Plug in your devices**, in any order, at any time. Kursor notices on its own.
3. **Pick a profile** in the sidebar or the menu bar. Keyboard and mouse switch together.
4. **Edit it** if you like. Changes save and reach the devices as you make them.
5. **Give a profile an app** (Xcode, a game) and it turns on when that app comes to the front.
6. **Close the window.** Kursor stays in the menu bar; ⏻ quits it completely.

**Overview:** the app talks to each device in its own language over one USB transport.

```mermaid
flowchart LR
  UI["Menu bar / Dashboard"] --> M["App model"] --> D["Drivers"] --> H["IOKit HID"] --> Dev["Your mouse and keyboard"]
  P[("profiles.json")] <--> M
```

**Switching a profile:** one click saves the profile and updates both devices.

```mermaid
flowchart LR
  A["Pick a profile"] --> B["Save profiles.json"] --> C["Keyboard: colour, effect"] & D["Mouse: DPI, lighting"] --> E["Status updated"]
```

<details>
<summary>How Kursor finds devices</summary>

<br>

macOS tells Kursor when a device is plugged in or removed, and unknown devices must prove
themselves before Kursor sends them anything.

```mermaid
flowchart LR
  S["Scan USB and Bluetooth HID"] --> L{"Logitech HID++?"} -->|has DPI| Mo["Mouse"]
  S --> E{"Evision 320F?"} -->|handshake OK| K["Keyboard"]
  S --> LA{"LampArray?"} --> DL["Dynamic Lighting"]
```

</details>

<details>
<summary>How releases are built</summary>

<br>

Pushing a `v*` tag runs the release workflow on GitHub Actions. When GitHub has no Mac free,
the same steps run on my Mac (1.0.1 to 1.0.5 were built that way).
1.0.2 moved to a new signing certificate, so if you update from 1.0.0 or 1.0.1, switch Input
Monitoring on again once ([details](SECURITY.md#how-the-app-is-protected)).

```mermaid
flowchart LR
  T["Tag v*"] --> CI["swift test"] --> B["bundle.sh: build, sign"] --> Z["Zip + SHA-256"] --> A["Attest"] --> R["GitHub Release"]
```

</details>

Some things I was careful about:

- **It never wears out the hardware.** Mouse lighting and DPI are set in the mouse's RAM.
  The keyboard's stored effect is only written on a profile switch or an edit, at most once
  a second, so dragging a slider can't hammer its memory.
- **It reads only what it asked for.** Both devices put their settings channel on the same
  USB connection as typing and clicking. Kursor keeps only the replies to its own commands
  and drops every other report, keystrokes included, before it's even copied.
- **Unknown devices have to prove themselves.** A keyboard that isn't mine must answer a
  read-only handshake, and a Logitech device must report a DPI feature, before Kursor
  sends it anything.

<details>
<summary>The three device languages in more detail</summary>

<br>

- **Evision keyboards.** The keyboard's stored effects are written in small chunks to its
  memory, and the music visualiser uses the keyboard's live mode, which sets every key's
  colour without touching that memory. The protocol is written up in
  [docs/keyboard-protocol.md](docs/keyboard-protocol.md).
- **Logitech HID++ 2.0.** Kursor asks the mouse which features it has (DPI, lighting, its
  name) and only uses those. Behind a receiver it checks each paired slot for a mouse.
- **Dynamic Lighting (HID LampArray).** Every device describes its own reports, so Kursor
  parses the HID report descriptor instead of assuming a layout, then maps each lamp's
  position onto the visualiser's grid.

</details>

## Project structure

```
kursor/
├── Package.swift               Swift package: KursorCore, KursorApp, kursor-probe
├── Makefile                    make test, run, app, zip, probe, clean
├── Sources/
│   ├── KursorApp/              The menu bar app and dashboard window (SwiftUI)
│   │   ├── KursorApp.swift     App entry: menu bar extra and dashboard
│   │   ├── AppModel.swift      Profiles, device status, applying profiles
│   │   ├── DashboardView.swift Profiles, lighting and DPI cards
│   │   ├── DevicesView.swift   The Devices page
│   │   └── ...                 Colour wheel, menu bar, theme, sound controller
│   ├── KursorCore/             No UI, unit-tested
│   │   ├── HID/                IOKit wrapper, device watcher, report descriptor parser
│   │   ├── HIDPP/              Logitech HID++ 2.0: messages, DPI, lighting
│   │   ├── Devices/            Evision and Logitech drivers, write throttle
│   │   ├── Lighting/           Dynamic Lighting (HID LampArray)
│   │   ├── Audio/              System audio tap, sound analysis, visualiser
│   │   ├── Profiles/           Profiles, auto-switch by app, JSON storage
│   │   └── Updates/            The update check
│   └── kursor-probe/           Command-line tool for testing devices
├── Tests/KursorCoreTests/      Unit tests
├── Resources/                  Info.plist, entitlements and app icon
├── scripts/                    bundle.sh (build, sign, zip) and helpers
├── docs/                       Keyboard protocol, design notes, probe logs, screenshots
└── .github/workflows/          ci.yml and release.yml
```

## Install

### Option 1: download the app

**Download** (macOS 15 or later on Apple silicon): get `Kursor-1.0.5-arm64.zip` from
[Releases](https://github.com/Nirav-exe/Kursor/releases/latest), unzip it and move
**Kursor.app** to Applications. [SECURITY.md](SECURITY.md#verify-a-download) shows how to
check the download's checksum and signature.

The release is signed with my own certificate, not notarised by Apple (that needs a paid
Apple Developer account), so macOS blocks the first launch. To open it the first time:

1. Open Kursor once. When macOS says it can't check the app, click **Done**.
2. Go to **System Settings > Privacy & Security**, scroll to **Security**, and click
   **Open Anyway**. The button stays there for about an hour after the blocked launch.
3. Enter your login password, then click **Open**.

After that it opens normally. More on why: [SECURITY.md](SECURITY.md#why-macos-shows-a-warning-the-first-time).

### Option 2: build from source

You need Xcode 16 or later and macOS 15 or later on Apple silicon.

#### 1. Get the code

```sh
git clone https://github.com/Nirav-exe/kursor.git
```

```sh
cd kursor
```

#### 2. Run the tests

```sh
make test
```

#### 3. Build, sign and open Kursor Dev

```sh
make run
```

This makes `dist-dev/Kursor Dev.app`, a separate app with its own macOS permissions, settings and profiles, so test builds never disturb the Kursor you use every day. It has an orange icon with a DEV badge, and DEV next to its menu bar icon. Quit one before opening the other, because both control the same keyboard and mouse. A build you make yourself opens without the first-launch warning.

| Command | What it makes |
| --- | --- |
| `make app` | `dist-dev/Kursor Dev.app` |
| `make run` | The same, then opens it |
| `make release` | `dist/Kursor.app`, **replacing the one there** |
| `make zip` | The same as `make release`, plus a zip with a checksum |

To keep Kursor Dev's permissions when you rebuild, run `scripts/make-signing-cert.sh` once. It makes a signing certificate that stays on your Mac.

### Permissions

On first launch macOS asks for **Input Monitoring**, which Kursor needs to talk to the devices. If you use a Music-style profile, it also asks for **Screen & System Audio Recording**. The **Settings** page in the dashboard shows both and opens the right System Settings pane.

## Where to find it

- **Dashboard:** opens when Kursor starts. While it's open, Kursor shows in the Dock and
  in Cmd-Tab like any app. Close the window and Kursor keeps running quietly.
- **Menu bar:** Kursor's small white "|<" mark (black on a light menu bar), top right. Click it to switch profiles or
  open the dashboard. On a MacBook with a notch, the icon can hide behind the notch when the
  menu bar is full.
- **Open it again:** opening Kursor.app while it's running brings the dashboard back.
- **Quit:** the ⏻ button in the dashboard or the menu bar asks first, then closes everything.

## Privacy and security

Kursor is built so that your data stays on your Mac.

- **One network request, the update check.** When you open Settings or press Check now, Kursor asks `api.github.com` for its latest release. It sends only a standard request with the app version in the User-Agent, and never downloads anything. No analytics, no crash reporter and no automatic installs.
- **It reads only what it asked for.** Input Monitoring is needed because the devices' settings channel shares a USB connection with typing and clicking. Kursor keeps only the replies to its own commands and drops every other report, keystrokes included.
- **Sound is never recorded.** Kursor listens to the Mac's audio only while a Music-style profile is active, and analyses it in memory.
- **One file on disk:** `~/Library/Application Support/Kursor/profiles.json`.
- **Signed and checkable releases.** Every release is signed with Kursor's own release certificate (new from 1.0.2), ships a SHA-256 checksum and runs with the hardened runtime. Releases built by GitHub Actions also carry a build-provenance attestation.

Full details, including how to verify a download: [SECURITY.md](SECURITY.md).

### Good to know

- **Rebuilding resets permissions, unless you sign your builds.** Without a certificate, each
  build gets a new signature, so macOS forgets Input Monitoring and asks about system audio
  again. Run `scripts/make-signing-cert.sh` once to avoid it. Otherwise, remove Kursor Dev in
  System Settings > Privacy & Security > Input Monitoring, add the new
  `dist-dev/Kursor Dev.app` and switch it on. Signed releases don't have this problem.
- **G HUB and Kursor don't share.** If Logitech G HUB is running, it may overwrite Kursor's
  settings. Quit it first.
- **Only two devices are confirmed so far.** The others in "Also works with" above follow
  public protocol documentation and show as Untested in the app until someone tries them.

## What's next

- [x] Keyboard and mouse lighting, DPI and profiles
- [x] Music-reactive lighting on both devices
- [x] Profiles that switch with the front app
- [x] Every Logitech HID++ mouse, Evision keyboards and Dynamic Lighting devices
- [x] Sticker-style dashboard with a Light/Dark theme switch, Devices page and in-app colour wheel
- [x] A signed download under Releases (latest: v1.0.5)
- [ ] Macros

## Probe your devices

`kursor-probe` is a small command-line tool for discovering and testing devices:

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

The raw output from my own devices is in [docs/](docs/), for comparison.

## Support

If Kursor saves you from running two vendor apps, a coffee keeps it going. Thank you!

<a href="https://buymeacoffee.com/niravniyarb"><img src="https://img.shields.io/badge/Buy_me_a_coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy me a coffee"></a>

The same cup sits next to ⏻ in the app. It just opens this page in your browser; Kursor itself never goes online.

## Credits and license

- The keyboard's stored-effect commands are ported from the MIT-licensed
  [evofox-ronin](https://github.com/sumitraj-saroj/evofox-ronin) project.
- The live per-key commands follow the protocol notes in
  [OpenRGB](https://gitlab.com/CalcProgrammer1/OpenRGB), reimplemented and confirmed on my keyboard.
- HID++ 2.0 is implemented from the public documentation in
  [libratbag](https://github.com/libratbag/libratbag) and [Solaar](https://github.com/pwr-Solaar/Solaar),
  and the list of Logitech receivers comes from Solaar's device list.
- Dynamic Lighting follows the LampArray usages in the USB HID Usage Tables and Microsoft's
  Dynamic Lighting documentation.

No code from OpenRGB, Solaar or Microsoft is included; see [NOTICE](NOTICE).

MIT licensed. Not affiliated with Logitech, Evision, Amkette (EvoFox) or Microsoft.

## Author

**Nirav Niyaran**

- GitHub: [@Nirav-exe](https://github.com/Nirav-exe)
- Instagram: [@niravniyaran](https://www.instagram.com/niravniyaran/)
