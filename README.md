# LanShare (working name)

Share files directly between devices on the same Wi-Fi, hotspot or LAN.
No cloud, no account, no internet needed.

Full plan: [docs/PLAN.md](docs/PLAN.md).

## Status: Phase 5 done (app UI, languages, accessibility)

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

Phase 2:
- PIN / QR sessions: a new 6-digit PIN and QR token per share; tokens are
  stored only as hashes, bound to the receiver's device ID, end when sharing stops.
- Every route except `/v1/info` and `POST /v1/session` needs the session token.
- Limits: 5 wrong PINs per minute per IP then 60 s lockout; 20 wrong PINs per
  share then the host must make a new PIN; 16 KB request bodies; 16 connections;
  3 downloads served at once (the rest get `503` + `Retry-After` and the
  receiver waits automatically).
- Host sees who is connected and what they download, and can disconnect them
  (their download stops at once). "New PIN" button.
- Device identity (private key) moved to Keychain / Android Keystore storage,
  with the Phase 1 identity migrated so security codes stay the same.

Phase 3:
- Transfer manager: queue with 3 downloads at a time, FIFO; "Download all".
- Automatic retry when the connection drops (after 2 s, 5 s, 15 s), resuming
  from the saved bytes; then the transfer waits as "interrupted" with Resume.
- A damaged file (SHA-256 mismatch) is downloaded once more from zero, then
  marked as failed; it never shows as completed.
- Kicked / PIN expired / sharing stopped: data is kept; entering the PIN again
  resumes every interrupted download from that sender.
- Saved in SQLite (Drift): after an app restart unfinished downloads show as
  interrupted; partial data older than 24 h is deleted; stray partial files are
  cleaned up; history keeps the last 500.
- Transfers tab: active downloads (progress, speed, time left, cancel/resume)
  and history (open, remove, clear).
- Fault-injection tests: a proxy cuts connections mid-download to test retry,
  resume, cancel, corruption and restart recovery.

Phase 4:
- Nearby list: sharing devices appear by themselves through mDNS
  (`_lanshare._tcp`, Bonsoir) plus a UDP broadcast fallback on port 47214
  (not on iOS). Tap a device, check the security code, enter the PIN.
  Adverts carry the start of the certificate fingerprint, so the connection
  is pinned before any data is sent.
- QR code on the sender (addresses, port, full fingerprint, one-share token):
  scanning it connects and unlocks with no PIN.
- All of a device's addresses are tried at once; the first that answers wins.
- Network changes (Wi-Fi ↔ hotspot, new IP) are noticed within 5 s: the list
  is cleared, discovery restarts and the sender re-advertises.
- "Can't find it?" help after 10 s, and clear advice when a connection fails:
  sender not sharing, address on another network, or a network that blocks
  devices from talking to each other (use a hotspot).
- Discovery pauses while the app is in the background.

Phase 5, part 1 (the real app replaces the test screen):
- First run: welcome, device name, what permissions are for.
- Bottom tabs: **Nearby**, **Share**, **Transfers**, **Settings**. Devices are
  looked for only while Nearby is on screen and the app is in front.
- Nearby: device cards, Scan QR code, Enter address, "Can't find it?" help,
  network chip. Tapping a device opens a PIN sheet (six boxes, security code,
  countdown after too many tries), then the device's files.
- Device files: categories (images, videos, audio, documents, apps, other),
  sort by name/size/type, select several or all, "Download (n) · size".
- Share: pick and review files with total size, Start sharing; while sharing:
  big PIN, QR, address with copy, who's connected (disconnect them), add or
  remove files, Stop (asks first if people are connected), "no network"
  banner, and a "Sharing · PIN" bar on the other tabs.
- Transfers: active and history with filters (all / completed / failed) and a
  detail screen (sender, times, verified or size-checked, error, actions).
- Settings: device name, security code, visible to nearby devices, stop
  sharing automatically (never / 15 min / 1 h), save location, what to do with
  same-name files, network diagnostics (interfaces and why each is used or
  not, discovery status, connection test with timing and advice), about.

Phase 5, part 2:
- All UI text is in `lib/l10n/app_en.arb` and `app_bn.arb` (gen-l10n).
  Settings → Language picks System, English or বাংলা. The Bangla strings
  were machine-drafted and need review by a native speaker.
- Errors carry a code; the UI translates them (`l10n.describe`), and unknown
  codes from newer peers fall back to the English message. A wrong PIN now
  says how many tries are left.
- Android: "Share → LanShare" from any app adds the files to the Share tab.
  The iOS share extension needs Xcode and is planned for Phase 6.
- Accessibility: tooltips on every icon button, one labelled PIN field for
  screen readers, spoken PIN digits, section headers, download progress
  announced at 25% steps and on completion, tested at 2× text in light and
  dark themes.

Next: Phase 6 (background service, MediaStore, iOS share extension,
platform hardening). See docs/PLAN.md §25.
Android content-URI streaming (no copy of picked files) still needs a device
test: picked files without a path are copied to the cache for now.

## Try it on two devices

```bash
flutter pub get
flutter run            # on device A, then on device B
```

1. Put both devices on the same Wi-Fi (or turn on a hotspot on one and join it from the other).
2. On both: go through the three welcome screens (give each device a name).
3. Device A: **Share** → **Pick files** → **Start sharing**.
4. Device B: **Nearby**, then one of:
   - tap device A, check the security code matches, type the PIN;
   - **Scan QR code** and point at device A's screen (no PIN needed);
   - **Enter address** shown on device A (e.g. `192.168.1.10:47213`) → PIN.
5. Pick files → **Download**. Watch progress in **Transfers**.
6. Note in `docs/network-tests.md` whether device A showed up under Nearby on that network.

"verified" means the SHA-256 matched. Device A lists device B under **Connected**.
If something doesn't work, **Settings → Network diagnostics** shows what each
device sees and can test a connection to the other one.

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
dart run build_runner build   # after changing the database schema
```

Code layout follows docs/PLAN.md §8.2: `lib/app` (root, home, services),
`lib/protocol` (wire DTOs), `lib/core` (security, network, storage, utils),
`lib/features/*` (onboarding, discovery, connection, hosting, transfer,
settings, each with its screens and cubits), `lib/shared/widgets`.
