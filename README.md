# NothingBuds

An unofficial, native macOS menu-bar app for Nothing earbuds — a Mac take on the Nothing X app.
SwiftUI, no dependencies.

**Features:** battery (L / R / case), noise control (Max, Mid, Light, Adaptive, Off, Transparency), raw console for protocol debugging.

> Not affiliated with Nothing Technology Limited. Uses a community reverse-engineered protocol.

## Status — please read

This was written without access to a Mac or to the earbuds, so **it has not been compiled or tested.**
Expect to fix a few small things on first build.

| Piece | Confidence |
|---|---|
| Frame layout and ANC command (`0xF00F`, payload `01 <mode> 00`) | Taken from a published Ear (2) capture |
| ANC modes 1–4 (High/Mid/Low/Adaptive) | Confirmed in that capture |
| Off = 5, Transparency = 7 | Community-reported, unverified |
| **CRC-16 checksum** | **Unverified.** CRC-16/MODBUS did not match the sample frames |
| Battery command `0xC007` and decoding | Community-reported, unverified |
| RFCOMM channel 15 | Reported for Ear (2); other models may differ |

If a command does nothing, the checksum is the likely cause. Edit `CRC.crc16` in `Protocol.swift`.
The in-app **Console** shows traffic and lets you send raw hex, e.g. replay the known-good frame from the capture:

```
55 60 01 0f f0 03 00 cf 01 01 00 e6 6f
```

If that frame switches your buds to Max ANC, your channel is right and only the checksum logic needs fixing.

## Build

Requires macOS 13+ and Xcode or the Command Line Tools.

```bash
chmod +x build.sh
./build.sh
open build/NothingBuds.app
```

1. Pair your earbuds in **System Settings › Bluetooth** first.
2. Close the Nothing X app / any other client (buds accept one control connection).
3. Click the 🎧 icon in the menu bar → **Connect**. Allow the Bluetooth permission prompt.

## Publish to GitHub

```bash
git init && git add . && git commit -m "Initial commit"
gh repo create NothingBuds --public --source=. --push
```

## License

MIT
