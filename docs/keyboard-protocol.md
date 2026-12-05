# EvoFox Ronin TKL protocol notes

The vendor's configuration software is Windows-only and the protocol is not documented.
This file collects what we learn.

## Step 1: identify the keyboard (Mac)

```sh
swift run kursor-probe list
```

Note the keyboard's vendor ID (VID) and product ID (PID), and which interfaces have a
vendor usage page (0xFF00 or higher). Then dump their report descriptors:

```sh
swift run kursor-probe descriptors <VID> <PID>
```

Paste both outputs below. Many keyboards in this class use a common controller chip whose
protocol is already decoded by open-source projects such as OpenRGB; the IDs tell us.

## Step 2 (if needed): capture the Windows app

1. On a Windows PC, install Wireshark with USBPcap and the EvoFox Ronin software.
2. Start capturing on the USB bus the keyboard is on.
3. In the EvoFox app, change one thing at a time with a pause between: red, green, blue,
   brightness 0 and 100, wave mode on.
4. Save the capture (.pcapng) and note the time of each change.

## Findings

- VID / PID: _pending_
- Lighting interface: _pending_
- Static colour command: _pending_
- Per-key frame command: _pending_
