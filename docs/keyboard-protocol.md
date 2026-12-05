# EvoFox Ronin keyboard protocol

The EvoFox Ronin wired keyboards use an **Evision VS11K09A** controller, USB ID
**0x320F:0x5055** (reported in [OpenRGB issue #5131](https://gitlab.com/CalcProgrammer1/OpenRGB/-/issues/5131)).
The protocol was reverse-engineered from the Windows app by
[sumitraj-saroj/evofox-ronin](https://github.com/sumitraj-saroj/evofox-ronin) (MIT licence).
Kursor's Swift version is in `Sources/KursorCore/Devices/EvisionProtocol.swift`.

## Framing

All commands go to the vendor interface (USB interface 1) as 64-byte reports with report ID 0x04:

```
[0] 0x04          report ID
[1] checksum lo   16-bit sum of bytes 3...63
[2] checksum hi
[3] command       0x01 begin, 0x02 commit, 0x05 read chunk, 0x06 write chunk
[4] length        0x15 (21) for the lighting block
[5] offset lo     profile * 0x40
[6] offset hi
[7] 0x00
[8...] payload
```

The keyboard answers every command with a report 0x04 whose byte 3 repeats the command.
Report 0x03 comes from the volume knob and is ignored.

A lighting change is one transaction: **begin → write chunk → commit**, about 10 ms apart.

## Lighting block (21 bytes at byte 8)

| Byte | Meaning |
| --- | --- |
| 0 | onboard profile 0 to 2 |
| 1 | mode (1 wave, 2 cloud, 3 vortex, 4 spectrum, 5 breathing, 6 static, 7 reactive, 8 ripples, ... 19 custom, 20 off) |
| 2 | brightness 0 to 4 |
| 3 | speed, stored inverted (4 − speed) |
| 4 | reserved, 0 |
| 5 | 1 = rainbow colours, 0 = one colour |
| 6, 7, 8 | red, green, blue (the firmware caps each at 0xF7) |
| 9 | 8 (factory rate flag) |
| 20 | 0xFF (factory key mask) |

## Notes

- Settings are written to the keyboard's own memory, so they persist after unplugging.
  Kursor writes only on a real change, never once per audio frame, to avoid wearing that memory.
- Sound-reactive lighting therefore needs a streaming per-key command. The reference project
  has an unconfirmed per-key packet format (17-byte reports, banks 0x22/0x44); this is the
  next thing to test on hardware.
- The Ronin TKL is assumed to share 0x320F:0x5055. `kursor-probe list` confirms it.

## Try it

```sh
swift run kursor-probe keyboard info
swift run kursor-probe keyboard color 00C8FF
swift run kursor-probe keyboard mode wave 4 3
swift run kursor-probe keyboard modes
```
