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

- Stored settings (the block above) are written to the keyboard's own memory, so they persist
  after unplugging. Kursor writes them only on a real change (profile switch or edit),
  never per audio frame, to avoid wearing that memory. Live music colours use the RAM-only
  commands below.
- Sound-reactive lighting uses the live per-key commands instead (confirmed on the Ronin TKL,
  2026-12-05: capabilities report a 128-index colour map, a full frame takes about 11 ms):
  - `0x03` read capabilities, length 7: reply payload `AA 55 … ` with the map size at payload byte 5.
  - `0x12` live colours: 3 bytes (R, G, B) per LED index at offset `index × 3`, 56 bytes a packet.
    RAM only. LED index = column × 8 + row (rows 0 to 5, top to bottom); index 6 is not a key.
  - The keyboard returns to its stored effect about a second after the last `0x12`, so Kursor
    re-sends every 250 ms during quiet passages; `0x13` ends live mode at once.
  - These command numbers are from OpenRGB's EVisionV2 keyboard notes, which list 320F:5055.
- The Ronin TKL is assumed to share 0x320F:0x5055. `kursor-probe list` confirms it.

## Try it

```sh
swift run kursor-probe keyboard info
swift run kursor-probe keyboard color 00C8FF
swift run kursor-probe keyboard mode wave 4 3
swift run kursor-probe keyboard modes
```
