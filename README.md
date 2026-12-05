# LanShare (working name)

Share files directly between devices on the same Wi-Fi, hotspot or LAN.
No cloud, no account, no internet needed.

Full plan: [docs/PLAN.md](docs/PLAN.md).

## Status: Phase 1 (network proof)

Done:
- Device identity: random device ID + self-signed EC P-256 TLS certificate, stored on first run.
- HTTPS server (`shelf`) with protocol v1: `GET /v1/info`, `GET /v1/files`,
  `GET /v1/files/{id}` (Range, If-Range, ETag), `GET /v1/files/{id}/hash`.
- Files are reachable only by opaque ID from a registry of files the user picked.
- Client pinned to the sender's certificate fingerprint (trust on first use
  for manual IP; the screen shows a security code to compare).
- Downloader: streams to `.partial`, resumes with Range, hashes while writing,
  verifies SHA-256, cleans up filenames, numbers duplicates.
- Network interface selection (Wi-Fi / hotspot / Ethernet; VPN and mobile data excluded).
- Test screen: **Share** tab (pick files, start/stop, shows `IP:port`) and
  **Receive** tab (enter `IP:port`, list, download, open).

Not yet (next phases): PIN/QR sessions, automatic discovery (mDNS/UDP),
transfer queue and history, background service. See docs/PLAN.md §25.

## Try it on two devices

```bash
flutter pub get
flutter run            # on device A, then on device B
```

1. Put both devices on the same Wi-Fi (or turn on a hotspot on one and join it from the other).
2. Device A: **Share** → **Add files** → **Start sharing**. Note the address, e.g. `192.168.1.10:47213`.
3. Device B: **Receive** → enter that address → **Connect**. Check the security code matches device A's.
4. Download a file. "verified" means the SHA-256 matched.

Please record what happens on each network in `docs/network-tests.md`
(home Wi-Fi, router without internet, Android hotspot both ways, iPhone hotspot,
a network with client isolation).

Downloads are saved to:
- Android: `Android/data/com.lanshare.lan_share/files/LanShare`
- iOS: Files app → On My iPhone → LanShare → LanShare
- macOS: `~/Downloads/LanShare`

## Development

```bash
flutter analyze
flutter test           # unit tests + HTTPS loopback integration tests
```

Code layout follows docs/PLAN.md §8.2: `lib/protocol` (wire DTOs),
`lib/core` (security, network, utils), `lib/features/*` (hosting, connection,
transfer, proof screen).
