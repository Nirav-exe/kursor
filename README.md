<p align="center">
  <img src="docs/screenshots/app-icon.png" alt="Kursor's app icon: a K made of a keycap bar and a mouse pointer" width="140">
</p>

<h1 align="center">Kursor</h1>

<p align="center">
  <b>Lighting, music-reactive RGB, DPI and one-click profiles for your keyboard and mouse,</b><br>
  in one small native Mac app instead of Logitech G HUB and a vendor app that only runs on Windows.<br>
  Works with Logitech mice and Evision-controller keyboards, plus any brand's Dynamic Lighting devices,<br>
  like my Logitech G502 HERO and EvoFox Ronin TKL.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-15%2B-0A0D12?style=flat-square&logo=apple&logoColor=white" alt="macOS 15 or later">
  <img src="https://img.shields.io/badge/Apple_silicon-native-0A0D12?style=flat-square" alt="Apple silicon">
  <img src="https://img.shields.io/badge/Swift_6-SwiftUI-FF4D54?style=flat-square&logo=swift&logoColor=white" alt="Swift 6 and SwiftUI">
  <img src="https://img.shields.io/badge/network_calls-0-4BE08A?style=flat-square" alt="No network calls">
  <img src="https://img.shields.io/badge/license-MIT-4285FF?style=flat-square" alt="MIT license">
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#what-it-does">Features</a> ·
  <a href="#supported-devices">Devices</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="SECURITY.md">Privacy</a> ·
  <a href="#support">Support</a>
</p>

---

### <img src="docs/readme/icons/spark.svg" width="22" height="22" align="top"> Why I made it

I use an EvoFox Ronin TKL keyboard and a Logitech G502 HERO mouse on a Mac. Each one
wants its own app: EvoFox's software only runs on Windows, and Logitech G HUB is a big
app to keep running just for lighting and DPI. I wanted one lightweight, native Mac app
that controls both, switches them together with one click (a Coding, Gaming or Music
profile), and does things neither vendor app does on a Mac, like making both devices
light up to whatever music is playing. So I built Kursor.

Kursor works with Logitech mice in general and with keyboards built on an Evision
controller, not just my two.

**Status:** version 1.0 is out. [Download it](https://github.com/Nirav-exe/Kursor/releases/latest)
or build it from source (one command, below).

### <img src="docs/readme/icons/sliders.svg" width="22" height="22" align="top"> What it does

**One click, both devices.** Coding, Gaming and Music profiles, plus any you make. A
profile holds the keyboard's lighting, the mouse's lighting and the mouse's DPI levels,
and switching one changes both devices at once. Edits save and apply as you make them.

**Profiles that switch themselves.** Give a profile an app, like Xcode or a game, and
Kursor switches to it when that app comes to the front.

**Lights that follow the music.** Kursor listens to whatever the Mac is playing and turns
it into bass, mid and treble. The keyboard becomes an equaliser with falling notes, a pulse
or ripples across the keys, and the mouse changes colour with the beat. Nothing is recorded.

**Keyboard lighting.** A solid colour from an in-app colour wheel, or any of the keyboard's
19 built-in effects (wave, ripples, rain, fireworks and more), with brightness and speed.

**Mouse lighting and DPI.** The G502's logo and DPI strip can be solid, breathing, colour
cycle or match the keyboard. DPI goes from 100 to 25,600, picked from a scroller of presets,
with your own levels for the mouse's DPI button.

**A Devices page that tells you what's going on.** Each device shows how it's connected
(USB, receiver or Bluetooth), the protocol it speaks, its USB ID, what it can do and whether
Kursor can reach it.

**Lives in the menu bar.** Switch profiles from the menu bar without opening anything.
The ⏻ button asks first, then quits Kursor completely, with nothing left running.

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

### <img src="docs/readme/icons/devices.svg" width="22" height="22" align="top"> Supported devices

| | Also works with |
| --- | --- |
| **Logitech mice** | Any mouse that speaks HID++ 2.0: on a cable, on a LIGHTSPEED, Bolt, Unifying or Nano receiver, or over Bluetooth. DPI on all of them, lighting where the mouse has it. |
| **Keyboards with an Evision controller** | USB vendor 320F, like EvoFox. Kursor uses one only after it answers a read-only handshake, so a board that speaks something else is never written to. |
| **Any brand's Dynamic Lighting devices** | Keyboards and mice with HID LampArray, the standard Windows uses. Kursor sets their colour and brightness, and the music visualiser spreads across their lights by position. |

**My setup:** Logitech G502 HERO and EvoFox Ronin TKL, both tried on my desk.

<sub>Logitech keyboards aren't supported yet: they speak HID++ too, but Kursor skips them.
Devices other than my two show as <b>Untested</b> in the app until someone confirms them.
Have one? I'd love to hear whether it works.</sub>

### <img src="docs/readme/icons/flow.svg" width="22" height="22" align="top"> How it works

**Using it, step by step**

1. **Open Kursor.** The first time, macOS asks for **Input Monitoring** (see [Privacy](#privacy-in-short)).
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

Pushing a `v*` tag runs the release workflow on GitHub Actions.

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
<summary>Three device languages, and where the code lives</summary>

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

| Folder | What's in it |
| --- | --- |
| `Sources/KursorCore` | Device protocols, profiles, sound analysis and storage. No UI, unit-tested. |
| `Sources/KursorApp` | The SwiftUI menu bar extra and dashboard window. |
| `Sources/kursor-probe` | A command-line tool for discovering and testing devices. |
| `docs/` | The keyboard protocol, design notes and raw probe logs from my devices. |

</details>

### <img src="docs/readme/icons/install.svg" width="22" height="22" align="top"> Install

**Download** (macOS 15 or later on Apple silicon): get `Kursor-1.0.0-arm64.zip` from
[Releases](https://github.com/Nirav-exe/Kursor/releases/latest), unzip it and move
**Kursor.app** to Applications. [SECURITY.md](SECURITY.md#verify-a-download) shows how to
check, with `Kursor-1.0.0-arm64.zip.sha256`, that the download is the one GitHub built from
this code.

The release is signed with my own certificate, not notarised by Apple (that needs a paid
Apple Developer account), so macOS blocks the first launch. To open it the first time:

1. Open Kursor once. When macOS says it can't check the app, click **Done**.
2. Go to **System Settings > Privacy & Security**, scroll to **Security**, and click
   **Open Anyway**. The button stays there for about an hour after the blocked launch.
3. Enter your login password, then click **Open**.

After that it opens normally. More on why: [SECURITY.md](SECURITY.md#why-macos-shows-a-warning-the-first-time).

**Build from source** (needs Xcode 16 or later, macOS 15 or later on Apple silicon):

```sh
git clone https://github.com/Nirav-exe/kursor.git
cd kursor
make test    # run the unit tests
make run     # build, sign and open Kursor.app
```

A build you make yourself opens without the first-launch warning.

On first launch macOS asks for **Input Monitoring**, which Kursor needs to talk to the
devices (see [Privacy](#privacy-in-short)). If you play music through a Music-style profile,
it also asks for **System Audio Recording**.

### <img src="docs/readme/icons/menubar.svg" width="22" height="22" align="top"> Where to find it

- **Dashboard:** opens when Kursor starts. While it's open, Kursor shows in the Dock and
  in Cmd-Tab like any app. Close the window and Kursor keeps running quietly.
- **Menu bar:** Kursor's red and blue "|<" mark, top right. Click it to switch profiles or
  open the dashboard. On a MacBook with a notch, the icon can hide behind the notch when the
  menu bar is full.
- **Open it again:** opening Kursor.app while it's running brings the dashboard back.
- **Quit:** the ⏻ button in the dashboard or the menu bar asks first, then closes everything.

### <img src="docs/readme/icons/shield.svg" width="22" height="22" align="top"> Privacy, in short

No internet access, no analytics, no crash reporter, no auto-updater. Kursor needs Input
Monitoring because the devices' settings channel shares a USB connection with typing and
clicking; it only reads replies to its own commands. It listens to the Mac's sound only
while a Music-style profile is active, and never records it. It keeps one file:
`~/Library/Application Support/Kursor/profiles.json`. Full details: [SECURITY.md](SECURITY.md).

### <img src="docs/readme/icons/alert.svg" width="22" height="22" align="top"> Known limitations

- **Rebuilding resets Input Monitoring.** A build you make yourself gets a new signature
  each time, so macOS forgets the permission. Remove Kursor in System Settings > Privacy &
  Security > Input Monitoring, add the new `dist/Kursor.app` and switch it on. Signed
  releases won't have this problem. If you rebuild often, `scripts/make-signing-cert.sh`
  makes a local signing certificate that avoids it.
- **G HUB and Kursor don't share.** If Logitech G HUB is running, it may overwrite Kursor's
  settings. Quit it first.
- **Only two devices are confirmed so far.** The others in "Also works with" above follow
  public protocol documentation and show as Untested in the app until someone tries them.

### <img src="docs/readme/icons/roadmap.svg" width="22" height="22" align="top"> What's next

- [x] Keyboard and mouse lighting, DPI and profiles
- [x] Music-reactive lighting on both devices
- [x] Profiles that switch with the front app
- [x] Every Logitech HID++ mouse, Evision keyboards and Dynamic Lighting devices
- [x] Sticker-style dashboard with a Light/Dark theme switch, Devices page and in-app colour wheel
- [x] A signed download under Releases (v1.0.0)
- [ ] Macros

<details>
<summary><img src="docs/readme/icons/terminal.svg" width="22" height="22" align="top"> <b>Probe your devices</b> with <code>kursor-probe</code></summary>

<br>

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

</details>

### <img src="docs/readme/icons/stack.svg" width="22" height="22" align="top"> Built with

**app** `Swift 6` `SwiftUI` `AppKit` `Light and Dark themes` `SwiftPM`<br>
**hardware** `IOKit HID` `HID++ 2.0` `HID LampArray` `report descriptor parsing`<br>
**sound** `Core Audio process tap` `FFT band analysis`<br>
**quality** `XCTest (83 tests)` `GitHub Actions CI` `hardened runtime` `pinned actions`

### <img src="docs/readme/icons/coffee.svg" width="22" height="22" align="top"> Support

If Kursor saves you from running two vendor apps, a coffee keeps it going. Thank you!

<a href="https://buymeacoffee.com/niravniyarb"><img src="https://img.shields.io/badge/Buy_me_a_coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy me a coffee"></a>

The same cup sits next to ⏻ in the app. It just opens this page in your browser; Kursor
itself never goes online.

### <img src="docs/readme/icons/scroll.svg" width="22" height="22" align="top"> Credits and license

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
