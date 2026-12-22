# Security and privacy

Kursor is a small, open-source utility. This page explains exactly what it can
touch on your Mac, and how to check that the app you downloaded is the app
built from this code.

## What Kursor can access

| Access | When | Why |
| --- | --- | --- |
| Keyboard and mouse settings channels (USB HID), which needs macOS **Input Monitoring** | Always | To change lighting and DPI. On both the EvoFox Ronin and the G502 the settings channel shares one USB interface with the typing/clicking collections, so macOS treats opening it as input monitoring. Kursor only looks for the device's replies to its own commands (`EvoFoxRoninDriver.receive`, `HIDPPChannel.receive`); every other report, keystrokes included, is dropped by report ID before it is even copied (`HIDDevice.acceptedReportIDs`), never stored, logged or sent anywhere. |
| The Mac's sound output (macOS "System Audio Recording" permission) | Only while the active profile uses a sound style (like Music) | So the keyboard and mouse lights can follow your music. Sound is turned into a few volume levels in memory and thrown away. Nothing is recorded or saved. |
| Files | Always | One file: `~/Library/Application Support/Kursor/profiles.json` (`Kursor Dev/profiles.json` for the development build). |
| Network | Only when you open the Settings page or press **Check now** | The update check (`UpdateChecker.swift`), Kursor's only network request: it asks `api.github.com` for the latest release. It sends nothing but a standard request with the app version in the User-Agent, keeps no cookies or cache, and never downloads or installs anything. As with any website, GitHub sees your IP address. No analytics and no crash reporter. |

macOS has no Info.plist text for the Input Monitoring prompt, so this page is the
explanation. Releases are all signed with the same certificate, so macOS keeps the
permission when you update. Unless you make a local certificate, builds you make yourself are signed ad-hoc and get a new
identity each time, so after rebuilding you turn it on again in System Settings >
Privacy & Security > Input Monitoring (see `scripts/make-signing-cert.sh` in the README to avoid that).

Lighting changes never wear the devices' memory: the mouse's lights and DPI are set in
its RAM, and the keyboard's live music colours are RAM only. Only a profile switch or
an edit writes the keyboard's stored effect.

## How the app is protected

- **Hardened runtime** is on. The only extra entitlement is `com.apple.security.device.audio-input`
  (see `Resources/Kursor.entitlements`). Kursor has no Accessibility access and cannot
  type or click for you.
- **Code signature**: release builds are signed with Kursor's own self-signed certificate.
  From 1.0.2 on it is "Kursor Release Signing 2", SHA-1
  `0F:74:CF:47:1B:EF:10:E3:E0:46:D3:F3:E0:D7:9C:13:1C:D0:0F:F4`. 1.0.0 and 1.0.1 were signed
  with "Kursor Release Signing", SHA-1 `DC:13:D8:B5:8D:3D:48:EE:8A:52:72:8D:06:14:ED:D6:84:82:D3:8D`;
  its private key was lost, so 1.0.2 moved to a new certificate. **If you update from 1.0.0 or
  1.0.1, switch Input Monitoring on again once**: in System Settings › Privacy & Security ›
  Input Monitoring, remove Kursor, add it again and turn it on. macOS refuses to run the app
  if any file inside it is changed after the build, and keeps your permissions across updates
  that share a certificate. It is not an Apple Developer ID, so the
  first-open warning below still applies.
- **Public builds**: tagged releases are built by GitHub Actions from the tagged commit
  (`.github/workflows/release.yml`) when a GitHub Mac runner is free, and the build log is
  public. 1.0.1, 1.0.2 and 1.0.3 were built on my Mac with the same steps (`scripts/bundle.sh --zip`),
  so they have no attestation. From 1.0.3 on, release zips no longer carry macOS AppleDouble
  (`._`) files, so unzipping with `unzip` instead of Finder keeps the signature valid.
- **Checksums and provenance**: each release ships a SHA-256 checksum. Releases built by GitHub
  Actions also carry a signed build-provenance attestation.

## Verify a download

```sh
# 1. The checksum must match the SHA-256 in the release notes
#    (use the file name of the version you downloaded)
shasum -a 256 Kursor-1.0.3-arm64.zip

# 2. For releases built by GitHub Actions, confirm it built this exact file from this repository
#    (1.0.1, 1.0.2 and 1.0.3 were built on my Mac, so they have no attestation;
#    for them, steps 1 and 3 are the checks)
gh attestation verify Kursor-<version>-arm64.zip --repo Nirav-exe/kursor

# 3. After unzipping, check the signature and entitlements
codesign --verify --strict --verbose=2 Kursor.app
codesign -d --entitlements - Kursor.app
# The certificate's SHA-1 must match the one above for your version
codesign -d --extract-certificates=/tmp/kursor-cert Kursor.app && openssl x509 -inform der -in /tmp/kursor-cert0 -noout -fingerprint -sha1
```

## Why macOS shows a warning the first time

Kursor is not notarized by Apple (that needs a paid Apple Developer account), so on first
open macOS says it "cannot check it for malicious software". This is expected for
independent open-source apps. Since macOS 15 Sequoia, right-click > Open no longer skips
this check, so after verifying the download as above:

1. Open **Kursor.app** once. When macOS says it can't check it, click **Done**.
2. Open **System Settings > Privacy & Security**, scroll down to **Security** and click
   **Open Anyway** next to the Kursor message. The button stays for about an hour after
   the blocked open.
3. Enter your login password, then click **Open**. macOS remembers this for the copy you
   opened. Each new version you download needs these steps once.

Prefer no warning at all? Build it yourself: `make app`. An app you compile on your own
Mac opens without the warning.

## Reporting a problem

Please open a private security advisory on the GitHub repository (Security tab >
Report a vulnerability) rather than a public issue.
