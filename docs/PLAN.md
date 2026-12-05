# LanShare: Full Project Plan

> **Working name:** "LanShare" is a placeholder. Rename freely.
> **Branch:** `usa-network` (in the `boilerplate` Flutter project)
> **Status:** Draft v1, 5 Dec 2026
> **Sources:** the two ChatGPT planning chats, plus a review of them. Corrections from that review are built in and marked **(fix)**.

---

## Contents

1. [Product summary](#1-product-summary)
2. [Frozen decisions and non-goals](#2-frozen-decisions-and-non-goals)
3. [Glossary](#3-glossary)
4. [Users and scenarios](#4-users-and-scenarios)
5. [Feature list by release](#5-feature-list-by-release)
6. [App flow](#6-app-flow)
7. [State machines](#7-state-machines)
8. [Architecture](#8-architecture)
9. [Network layer](#9-network-layer)
10. [Discovery](#10-discovery)
11. [Identity and security](#11-identity-and-security)
12. [Protocol specification (v1)](#12-protocol-specification-v1)
13. [Transfer engine](#13-transfer-engine)
14. [File sources and destinations](#14-file-sources-and-destinations)
15. [Local database](#15-local-database)
16. [Android specifics](#16-android-specifics)
17. [iOS specifics](#17-ios-specifics)
18. [UI and UX](#18-ui-and-ux)
19. [Error catalog and user messages](#19-error-catalog-and-user-messages)
20. [Settings](#20-settings)
21. [Non-functional requirements](#21-non-functional-requirements)
22. [Testing strategy](#22-testing-strategy)
23. [Diagnostics and logging](#23-diagnostics-and-logging)
24. [Packages](#24-packages)
25. [Roadmap: phases, tasks, exit criteria](#25-roadmap-phases-tasks-exit-criteria)
26. [Risk register](#26-risk-register)
27. [Release and store compliance](#27-release-and-store-compliance)
28. [Open questions](#28-open-questions)
29. [First two weeks on `usa-network`](#29-first-two-weeks-on-usa-network)

---

## 1. Product summary

LanShare lets people on the **same local network** (Wi-Fi router, mobile hotspot, or LAN) send files **directly between devices**. There is no cloud, no account and no internet requirement.

**Core principle:** Discover locally → Connect securely → Share explicitly → Transfer directly → Verify integrity.

**What makes it work:**

- Every device runs a small **HTTPS server** and can be both sender and receiver.
- Devices find each other with **mDNS (Bonjour/NSD)**, a **UDP fallback** (Android), or a **QR code / manual IP**.
- Files are **streamed**, never loaded into memory. They can be **resumed** with HTTP Range and are **verified** with SHA-256.
- Only files the user **explicitly picks** are reachable. Each has an opaque ID, never a file path.

**Reference:** LocalSend is an open-source Flutter app that solves a similar problem. Read its protocol and code before building ours, to learn from its decisions. Don't copy its ports, names or protocol IDs.

---

## 2. Frozen decisions and non-goals

### 2.1 Decisions

| # | Topic | Decision | Reason |
|---|---|---|---|
| D1 | Platforms | **Android first.** iOS designed for from day 1 and released second. Desktop (macOS/Windows) used for development, released later. | Android is the fastest to prove. iOS has the most restrictions, so we design around them early. |
| D2 | Sharing model | **Two-way protocol.** The MVP UI is **one sender, many downloaders**. Upload (push to a device) comes in v1.1. | Same server code, smaller first UI. |
| D3 | Background | **Foreground first.** The Android foreground service arrives in Phase 6. iOS stays foreground-only and says so honestly. | OS limits; avoid promising what can't work. |
| D4 | Networks | **Local first.** Remote or relay sharing is a possible future feature. The transfer layer doesn't care how the connection was made. | Keeps v1 simple without blocking the future. |
| D5 | Transport | **HTTP/1.1 over TLS (HTTPS)** from Phase 1. **(fix)** | Adding TLS later would change URLs, the QR code, mDNS data and the handshake. |
| D6 | Trust model | Self-signed certificate per device, **pinned by fingerprint**. Access by **session token** (PIN or QR). **Trusted devices** come in v1.1. **(fix)** | Pairing-approval for every device doesn't scale to a classroom. |
| D7 | Discovery | mDNS (all platforms) → UDP broadcast (**Android/desktop only**) → QR / manual IP. **(fix)** | iOS needs a special Apple-approved entitlement for raw multicast/broadcast sockets. |
| D8 | Storage | Local SQLite via **Drift**. No backend. | Persistence and resume. |
| D9 | State management | **Bloc/Cubit.** If the boilerplate already has a convention, follow the boilerplate. | Testable, explicit states fit the state machines below. |
| D10 | Hashing | SHA-256 computed **lazily in a background isolate**. The receiver hashes **while writing**. ETag = file ID + size + modified time. **(fix)** | Hashing a 4 GB video up front would block sharing. |

### 2.2 Non-goals for v1

- Sharing across different networks, a relay server, NAT traversal.
- Accounts, cloud sync, chat, messaging.
- Background hosting on iOS.
- Folder sync or permanent shared folders (v2 candidate).
- Wi-Fi Direct / Bluetooth transport (possible v2 for "no router at all", but hotspot covers most cases).
- Encryption of stored files at rest (the OS sandbox covers this).

---

## 3. Glossary

| Term | Meaning |
|---|---|
| **Host / Sender** | Device that is sharing files (its server is accepting sessions). |
| **Client / Receiver** | Device browsing and downloading from a host. |
| **Share session** | A period during which a host shares a set of files. It has a PIN and a QR token. |
| **Session token** | Short-lived bearer token a client gets after a valid PIN or QR token. |
| **Fingerprint** | SHA-256 of a device's TLS certificate (DER). This is the device's cryptographic identity. |
| **Device ID** | Random UUID, generated once per install. Stable identity for UI and database. |
| **Shared-file registry** | In-memory + database map of `fileId → source reference`. The only way the server resolves files. |
| **Partial file** | `*.partial` temp file holding an incomplete download. |
| **Isolation** | The network blocks device-to-device traffic (common on campus, hotel and public Wi-Fi). |

---

## 4. Users and scenarios

### 4.1 Personas

- **Student / classroom:** one teacher or student shares slides or a PDF with 10–30 people.
- **Friends / family:** send photos and videos phone-to-phone at home or over a hotspot.
- **Office:** move a big file (APK, zip, video) from phone to laptop, or between phones.
- **Offline group:** travel or remote area; one phone runs a hotspot, others join.

### 4.2 Core scenarios (MVP must pass all)

| ID | Scenario | Expected result |
|---|---|---|
| S1 | Two phones on home Wi-Fi with internet | Automatic discovery, download works |
| S2 | Router with **no internet** | Same as S1. The app never checks for internet. |
| S3 | Phone A runs a hotspot, B joins | Works; A can be the host |
| S4 | Hotspot client hosts, hotspot owner downloads | Works on most devices; tested per manufacturer |
| S5 | University/public Wi-Fi with isolation | mDNS/UDP fail, QR connect times out → **clear "network blocks devices" message** with the hotspot tip |
| S6 | 2 GB file, Wi-Fi drops at 60% | Transfer becomes *Interrupted*; resumes from 60% after reconnecting |
| S7 | 20 receivers download one 500 MB file | Host serves 3 at a time and queues the rest; host stays responsive |
| S8 | Wrong PIN 5 times | Client locked out for 60 s; host stays safe |
| S9 | Sender stops sharing during a download | Receiver shows "Sender stopped sharing"; partial data kept for 24 h |
| S10 | VPN on the host phone | Host advertises the Wi-Fi address only, not the VPN address |

---

## 5. Feature list by release

Priority: **P0** = MVP must-have, **P1** = v1.0, **P2** = v1.1+, **P3** = later.

### 5.1 Sharing (host side)

| Feature | P | Acceptance criteria |
|---|---|---|
| Pick files to share | P0 | Multiple files. Shows name, size, type. Can remove before or during sharing. |
| Start / stop sharing | P0 | Start → server listening + advertised. Stop → server closed, sessions dead, advertisements withdrawn within 2 s. |
| Share screen with PIN + QR + address | P0 | 6-digit PIN, QR, `IP:port` visible; tap to copy. |
| Live receiver list | P0 | Who is connected, what they're downloading, speed. |
| Kick a receiver | P1 | Revokes their token immediately; their active transfer is cut off. |
| Require-approval mode | P1 | Each new session shows an Accept/Deny prompt (for sensitive shares). |
| Share expiry | P1 | Auto-stop after 15 min / 1 h / never. |
| Add files while sharing | P1 | Receivers see them on their next refresh (or via an event). |
| Share from other apps (Android share sheet / iOS share extension) | P1 | "Share → LanShare" opens the share screen with those files. |
| Folder share (read-only) | P2 | Recursive listing, still by opaque IDs. |
| Browser download page | P2 | `https://IP:port/` shows a simple page for people without the app (PIN-protected). |

### 5.2 Receiving (client side)

| Feature | P | Acceptance criteria |
|---|---|---|
| Nearby devices list | P0 | Devices appear within 3 s on a normal network. Duplicates merged by device ID. Stale ones removed after 30 s. |
| Connect with PIN | P0 | Wrong PIN → clear message; lockout after 5 tries. |
| Connect by QR | P0 | Scan → connected without a PIN. |
| Connect by manual IP | P0 | Enter `IP[:port]` → connects or shows a specific error. |
| Browse files | P0 | List with name, size, type icon; sort by name/size/type. |
| Download one / multiple / all | P0 | Queued; 3 run at a time. |
| Progress, speed, time left | P0 | Updated ≥ 2× per second. |
| Cancel download | P0 | Partial file deleted. |
| Resume interrupted download | P1 | Continues from where it stopped, if the file didn't change. |
| Integrity check | P1 | SHA-256 verified; a mismatch never shows as "Completed". |
| Filename conflict handling | P0 | Auto-rename as `name (1).ext` (option in Settings: ask / rename / overwrite). |
| Open / share received file | P0 | Open with the system viewer. |
| Received history | P1 | List of received files with filters. |
| Category tabs (images, video, docs, APK, other) | P1 | Filter on the browse screen. |

### 5.3 Two-way and later

| Feature | P |
|---|---|
| Send files to a device (upload with the receiver accepting) | P2 |
| Trusted devices (pair once, auto-connect via mutual TLS) | P2 |
| Desktop release (macOS, Windows) | P2 |
| Text / clipboard sharing | P2 |
| Folder sync | P3 |
| Remote relay | P3 |
| Wi-Fi Direct transport | P3 |

---

## 6. App flow

### 6.1 Navigation map

```
Splash
 └─ First run? ── yes → Onboarding (3 steps) ─┐
                 no ─────────────────────────┤
                                             ▼
                                        Home (bottom nav)
      ┌──────────────┬──────────────┬──────────────┬──────────────┐
      Nearby          Share          Transfers      Settings
      │               │              │              ├─ Device name / visibility
      ├─ Device ──► PIN sheet         ├─ Active      ├─ Downloads location
      │   └─► Device files            ├─ History     ├─ Conflict policy
      │        └─► (download)         └─ Detail      ├─ Security
      ├─ Scan QR                                      ├─ Network diagnostics
      ├─ Enter IP                                     └─ About / licenses
      └─ "Can't find it?" help
                      │
                      ├─ Pick files → Review → Start sharing
                      └─ Sharing screen (PIN, QR, receivers, stop)
```

### 6.2 Onboarding (first run)

1. **Welcome:** "Share files with people on the same Wi-Fi or hotspot. No internet needed."
2. **Device name:** prefilled with the model name (e.g. "Pixel 8") and editable. Stored locally.
3. **Permissions explained:**
   - Android: notifications (for transfer progress, 13+), camera only when scanning QR.
   - iOS: a screen explaining **Local Network** access *before* the system prompt appears.
4. → Home (Nearby tab).

### 6.3 Flow: share files (host)

```
Share tab
 → [Pick files] (system picker; multi-select)
 → Review list (remove items; total size)
 → [Start sharing]
     ├─ Check: on a local network? (Wi-Fi/hotspot/Ethernet interface with private IPv4)
     │    no → "Connect to Wi-Fi or turn on hotspot" (with a button to open system settings)
     ├─ Start HTTPS server (preferred port, fall back to an OS-assigned port)
     ├─ Register files (opaque IDs; hashing starts in the background)
     ├─ Generate PIN + QR token
     ├─ Advertise: mDNS (+ UDP responder on Android)
     └─ Show the Sharing screen
 Sharing screen
     ├─ Big PIN, QR, "192.168.1.10:47213"
     ├─ Receivers list (name, file, %, speed) → [Kick]
     ├─ [Add files] / [Stop sharing]
     └─ Leaving the screen keeps sharing (banner on Home); app in background → see §16/§17
```

### 6.4 Flow: receive files (client)

```
Nearby tab (discovery runs while the tab is visible)
 ├─ Device card tapped
 │    → GET /v1/info (TLS; check the fingerprint matches the advertised one)
 │    → PIN sheet (skipped if connecting by QR)
 │    → POST /v1/session → token
 │    → Device files screen (GET /v1/files)
 │         → select → [Download]
 │         → Transfers tab shows progress
 ├─ [Scan QR] → parse → same as above, without the PIN
 ├─ [Enter IP] → GET /v1/info → TOFU fingerprint prompt ("Device 'Pixel 8', code 4F-A2-9C") → PIN → …
 └─ Nothing found after 10 s → "Can't find it?" card:
       • Make sure both devices are on the same Wi-Fi
       • Ask the sender to show the QR code
       • Some networks block devices from seeing each other → use a hotspot
```

### 6.5 Flow: interruption and resume

```
Downloading → network lost
 → state Interrupted, partial file kept
 → network back (same or a new IP)
 → rediscover the host by device ID (mDNS/UDP) or the last known address
 → session still valid? yes → GET with Range
                        no  → ask for the PIN again → new token → GET with Range
 → ETag changed? → "File changed on the sender" → restart from 0 (ask the user)
```

### 6.6 How the flow grows by version

| Version | Flow additions |
|---|---|
| v0.1 (proof) | One screen: Start server / Enter IP / Download test file |
| v0.2 (MVP) | Onboarding, Nearby, Share, Sharing screen, Device files, Transfers (active only) |
| v0.3 | QR scan, "Can't find it?" diagnostics, network-change recovery |
| v0.5 | Resume, verification, History, conflict handling, Android foreground notification |
| v1.0 | Polish, Settings complete, share-sheet entry, categories, iOS build |
| v1.1 | **Send** button on a device card (upload with accept prompt), trusted devices |
| v1.2 | Browser page, desktop apps |

---

## 7. State machines

### 7.1 Peer (as the client sees a remote device)

```
Discovered ──connect──► Connecting ──TLS ok──► Handshaken ──token──► Ready
     ▲                     │  │                    │                   │
     │                     │  └─fp mismatch──► Untrusted(!)            │
     │                     └─timeout/refused──► Unreachable            │
     │                                                                 │
     └──── advert seen again ◄── Lost (no advert 30 s / net change) ◄──┘
```

- Discovered ≠ Ready. The UI shows a different chip for each state.
- **Untrusted(!)**: the fingerprint differs from the one advertised or saved. Block the connection and show a warning.

### 7.2 Share session (host)

```
Idle → Starting → Sharing ⇄ (Paused: network lost) → Stopping → Idle
                     └─ expiry reached → Stopping
```

### 7.3 Transfer (download)

```
Queued → Connecting → Transferring → Verifying → Completed
   │          │            │             └─ hash mismatch → VerifyFailed
   │          │            ├─ network lost → Interrupted ──resume──► Connecting
   │          │            ├─ user cancel → Cancelled (partial deleted)
   │          │            └─ 4xx/5xx → Failed(reason)
   │          └─ 410/404 → Failed(FileGone)
   └─ user cancel → Cancelled
Interrupted ──24 h no resume──► Expired (partial deleted)
```

Final states: Completed, Cancelled, Failed, VerifyFailed, Expired. Only **Completed** moves the file to its final location.

---

## 8. Architecture

### 8.1 Layers

```
┌──────────────────────────────────────────────────────────────┐
│ Presentation  (screens, widgets, Cubits)                     │
├──────────────────────────────────────────────────────────────┤
│ Application   (use cases: StartSharing, ConnectToPeer,       │
│               DownloadFiles, ResumeTransfer …)               │
├──────────────────────────────────────────────────────────────┤
│ Domain        (entities, state machines, interfaces)         │
├───────────┬────────────┬────────────┬───────────┬────────────┤
│ Discovery │ Server     │ Transfer   │ Security  │ Network    │
│ engine    │ (shelf)    │ engine     │ (certs,   │ monitor    │
│ mDNS/UDP/ │ routes,    │ queue,     │ tokens,   │ interfaces,│
│ QR/manual │ auth, rate │ stream,    │ pinning)  │ changes    │
│           │ limiting   │ resume     │           │            │
├───────────┴────────────┴────────────┴───────────┴────────────┤
│ Platform     (file sources/sinks, foreground service,        │
│              permissions — platform channels where needed)   │
├──────────────────────────────────────────────────────────────┤
│ Persistence  (Drift SQLite, secure storage for private key)  │
└──────────────────────────────────────────────────────────────┘
```

**Rule:** presentation never touches sockets, files or the database directly. Engines know nothing about widgets.

### 8.2 Folder structure

```
lib/
├── main.dart
├── app/                      # app widget, router, DI setup, theme
├── core/
│   ├── network/              # network_monitor.dart, interface_selector.dart
│   ├── security/             # identity_service.dart, cert_generator.dart, pinning_client.dart, token_service.dart
│   ├── storage/              # database.dart (Drift), tables/, daos/
│   ├── platform/             # file_source.dart, file_sink.dart, foreground_service.dart
│   ├── errors/               # app_exception.dart, error_codes.dart
│   └── utils/                # formatters (bytes, speed, eta), logger
├── protocol/                 # shared DTOs + constants for v1 (used by server AND client)
│   ├── dto/                  # device_info.dart, file_entry.dart, session_request.dart, error_body.dart
│   └── constants.dart        # paths, headers, service type, ports
├── features/
│   ├── onboarding/
│   ├── discovery/            # data/ (mdns_discovery, udp_discovery), domain/, presentation/ (nearby)
│   ├── connection/           # peer_client.dart, session flow, PIN sheet, QR scan, manual IP
│   ├── hosting/              # local_server.dart, routes/, shared_file_registry.dart, sharing screen
│   ├── transfer/             # transfer_manager.dart, download_task.dart, hasher_isolate.dart, transfers UI
│   ├── history/
│   └── settings/
└── shared/
    ├── widgets/
    └── models/
test/  (mirrors lib/)
integration_test/
```

### 8.3 Key interfaces

```dart
abstract interface class NetworkMonitor {
  Stream<NetworkSnapshot> get changes;          // interfaces, chosen LAN address, type
  NetworkSnapshot get current;
}

abstract interface class DeviceDiscovery {
  Stream<List<DiscoveredPeer>> get peers;        // merged + de-duplicated by deviceId
  Future<void> start();
  Future<void> stop();
}

abstract interface class Advertiser {
  Future<void> advertise(AdvertInfo info);       // mDNS register (+ UDP responder)
  Future<void> withdraw();
}

abstract interface class LocalServer {
  Future<ServerAddress> start(ShareSession session);
  Future<void> stop();
  Stream<ServerEvent> get events;                // session opened, download started/finished, kicked
}

abstract interface class PeerClient {           // one per remote device, pins fingerprint
  Future<DeviceInfo> info();
  Future<SessionGrant> openSession(SessionRequest req);
  Future<List<FileEntry>> listFiles();
  Stream<List<int>> download(String fileId, {int from = 0, String? ifMatch});
}

abstract interface class TransferManager {
  Stream<List<Transfer>> get transfers;
  Future<void> enqueue(PeerRef peer, List<FileEntry> files);
  Future<void> cancel(String transferId);
  Future<void> resume(String transferId);
}

abstract interface class FileSource {           // platform-specific: path, content URI, security-scoped URL
  Future<int> length();
  Stream<List<int>> openRead([int? start, int? end]);
  Future<DateTime> lastModified();
}

abstract interface class FileSink {             // where finished downloads end up
  Future<String> commit(File partial, String desiredName); // returns final location
}
```

Every interface gets a **fake** for tests. Two `LocalServer` + `PeerClient` instances can run inside one test process over loopback.

### 8.4 Isolates and concurrency

- **Main isolate:** UI, Cubits, server (shelf is async I/O and fine on the main isolate at MVP scale).
- **Hasher isolate:** SHA-256 of shared files (host) and of resumed partial files (client).
- **Later, if profiling shows UI jank during transfers:** move the server and transfer engine into a long-lived background isolate and talk to it over ports.

### 8.5 Dependency injection

Use whatever the boilerplate already has (`get_it`, Provider, etc.). Otherwise use `get_it`, with all engines registered as singletons in `app/di.dart`.

---

## 9. Network layer

### 9.1 Interface selection (never hard-code an IP)

Algorithm in `InterfaceSelector`:

1. `NetworkInterface.list(includeLinkLocal: false, type: InternetAddressType.IPv4)`.
2. Drop loopback, and addresses outside private ranges (`10/8`, `172.16/12`, `192.168/16`). Allow `100.64/10` only behind a debug flag (it's often carrier or VPN space).
3. Drop interfaces whose names look like VPNs or mobile data: `tun*`, `ppp*`, `utun*`, `ipsec*`, `rmnet*`, `ccmni*`, `pdp*`, `clat*`.
4. Prefer, in order: Wi-Fi (`wlan*`, `en0` on iOS/macOS), hotspot AP (`ap*`, `swlan*`, `wlan1`, `bridge*` on iOS hotspot), Ethernet (`eth*`, `en*`).
5. If several remain, advertise **all** of them (mDNS can carry several A records; the QR lists several hosts). The client tries each in parallel and uses the first that completes the TLS handshake.

> Interface names vary by manufacturer. Log them all in diagnostics (§23) and grow the patterns from real-device data.

### 9.2 Network monitor

- Listen to `connectivity_plus` changes **and** re-scan interfaces every 5 s while sharing or discovering (some changes, such as a new DHCP IP, raise no event).
- Emit a `NetworkSnapshot { type, addresses, hasLan }` only when it actually changed.

| Event | Host action | Client action |
|---|---|---|
| LAN lost | Pause advertising; keep the server bound | Mark peers Lost; active transfers → Interrupted |
| LAN back, same IP | Re-advertise | Restart discovery; auto-resume interrupted transfers |
| LAN back, new IP | Rebind if needed; re-advertise with new IP; regenerate QR | Rediscover by device ID; resume |
| VPN on | Re-run selection (VPN excluded) | Same |
| Only mobile data | Show "Connect to Wi-Fi or turn on hotspot" | Same |

### 9.3 Detecting a network that blocks device-to-device traffic

The client concludes "isolation likely" when:

- a peer was discovered (mDNS/UDP) **but** the TCP connect to it times out (not refused), **or**
- a QR/manual connect to a same-subnet address times out after 5 s and both devices show a LAN address, **or**
- discovery finds nothing for 15 s while the host shows `Sharing`. In that case the user can tap "I'm sure they're sharing", which runs the QR/manual check.

Then it shows: **"This network doesn't let devices talk to each other (common on campus, hotel and public Wi-Fi). Turn on a hotspot on one phone and connect the other to it."**

It never retries forever: backoff 1 s, 2 s, 4 s, 8 s, then stop and show the message.

### 9.4 Ports

- Preferred server port: **47213** (placeholder; check it's not commonly used). If busy, bind port `0` and advertise whatever the OS assigned.
- UDP discovery port: **47214**.
- Ports are always carried in adverts and QR codes. Clients never assume the default.

---

## 10. Discovery

### 10.1 mDNS / DNS-SD (all platforms)

- Service type: `_lanshare._tcp`
- Instance name: the user's display name (the OS handles conflicts with "(2)" suffixes). **Identity comes from TXT, never from the name.**
- TXT record:

| Key | Example | Meaning |
|---|---|---|
| `v` | `1` | Protocol version |
| `id` | `3f2b…` (UUID) | Device ID |
| `fp` | first 16 bytes of the fingerprint, base64url | Lets the client pin before connecting |
| `os` | `android` / `ios` / `macos` / `windows` | Icon |
| `s` | `1` / `0` | Currently sharing |
| `pin` | `1` / `0` | PIN required |

- Package: **`bonsoir`** (register + browse; uses native NSD on Android and Bonjour on Apple). **(fix: not `multicast_dns`, which can't announce.)**
- Android: hold a `WifiManager.MulticastLock` while browsing (via platform channel, or check whether bonsoir does it).

### 10.2 UDP fallback (Android + desktop only)

- The client sends `DISCOVER` to the subnet broadcast address (from the interface IP + prefix) **and** to `255.255.255.255`, on port 47214, 3 times, 500 ms apart.
- The host answers with unicast `ANNOUNCE`.
- On iOS: **disabled** (needs the multicast entitlement; see risk R1). iOS clients still find Android hosts via mDNS.

```json
// DISCOVER
{ "t": "discover", "v": 1, "id": "<clientDeviceId>", "nonce": "<8 random bytes b64>" }
// ANNOUNCE
{ "t": "announce", "v": 1, "id": "<hostDeviceId>", "name": "Pixel 8", "port": 47213,
  "fp": "<fingerprint prefix>", "os": "android", "s": 1, "pin": 1, "nonce": "<echo>" }
```

Rules: ignore packets from our own ID, packets bigger than 1 KB, and versions we don't support. Rate-limit replies to 5 per second per sender IP. Drop duplicates by `(id, nonce)`.

### 10.3 QR code

```
lanshare://c?v=1&h=192.168.1.10,10.0.0.5&p=47213&fp=<full fingerprint b64url>&t=<qrToken>&n=Pixel%208
```

- `t` is the share session's QR token: valid **only while that share session lasts**, many people can use it, and the host can rotate it. It is **not** a permanent secret. **(fix)**
- Scanning gives the client everything it needs: addresses, port, a fully pinned fingerprint, and authorization.

### 10.4 Manual IP

- Input `192.168.1.10` or `192.168.1.10:47213`.
- No fingerprint is known in advance, so trust on first use: show the host's name + short fingerprint code (e.g. `4FA2-9C1E`). The host screen shows the same code, so the user can compare.

### 10.5 Peer list merging

- Key: device ID. Sources: mDNS, UDP, QR, manual, recent history.
- Keep the **last seen** time per source. A peer is removed if no source has seen it for 30 s (unless it's Ready with an active transfer).
- Sort order: Ready → Sharing → others, then by name.

### 10.6 Timings

| Thing | Value |
|---|---|
| mDNS browse | Continuous while the Nearby tab is visible; stopped in the background |
| UDP discover burst | On tab open, on pull-to-refresh, on network change; plus every 10 s for the first minute |
| Stale timeout | 30 s |
| "Can't find it?" card | After 10 s with no peers |

---

## 11. Identity and security

### 11.1 Device identity

- On first run, generate:
  - `deviceId` = UUID v4
  - an EC P-256 (or RSA-2048 if needed for compatibility) **key pair** and a **self-signed X.509 cert** (CN = deviceId, valid 10 years)
- Store the private key in **secure storage** (Keychain / Android Keystore via `flutter_secure_storage`). Keep the cert in app storage.
- `fingerprint = SHA-256(cert DER)`
- Settings → "Reset identity" regenerates everything; trusted peers will then see a new fingerprint.

> Certificate generation in pure Dart: `basic_utils` (X509 + CSR helpers) / `pointycastle`. Spike it in Phase 1: generate a cert, then `HttpServer.bindSecure` with a `SecurityContext` built from it.

### 11.2 TLS and pinning

- Server: `HttpServer.bindSecure(address, port, context)` + `shelf_io.serveRequests`.
- Client: a `HttpClient` **per peer**, whose `badCertificateCallback` returns true **only if** `sha256(cert.der) == expectedFingerprint`. **Never disable checks globally.**
- If the fingerprint is unknown (manual IP), use trust on first use with the visual code; after the user confirms, it's pinned for this session (and saved if they choose "trust this device" in v1.1).

### 11.3 Session access (MVP)

```
Client                                          Host
  │  GET /v1/info  (no auth)                      │
  │──────────────────────────────────────────────►│
  │◄── {id, name, v, fp, needsPin, sharing}       │
  │                                               │
  │  POST /v1/session {method:"pin", pin:"482913",│
  │      client:{id,name,os}}                     │
  │──────────────────────────────────────────────►│ check PIN (constant-time), rate limit,
  │                                               │ optional approval prompt (P1)
  │◄── 201 {token, expiresAt, permissions:["list","download"]}
  │                                               │
  │  GET /v1/files   Authorization: Bearer <token>│
  │──────────────────────────────────────────────►│
```

- PIN: 6 digits from a cryptographically secure RNG, new for each share session.
- QR method: `{method:"qr", token:"<qrToken>"}`.
- Token: 32 random bytes, base64url. The host stores only `sha256(token)`. Lifetime = until the share session ends, or 12 h. The host can revoke it (kick).
- The token is tied to the client's device ID (sent in the session request). Mismatches are rejected.

### 11.4 Trusted devices (v1.1)

- After a successful session, offer "Trust this device".
- Uses **mutual TLS**: the client presents its own cert, and the host checks the fingerprint against the trusted list, so no PIN is needed.
- Trusted devices still get only the permissions the host set.

### 11.5 Server hardening checklist

| Control | Value |
|---|---|
| Auth on every route except `/v1/info` | yes |
| PIN attempts | 5 per minute per client IP+ID, then 60 s lockout; 20 total per share session, then require a new PIN |
| Request body limit | 16 KB for JSON routes |
| Open connections | max 16; idle timeout 30 s |
| Concurrent downloads served | 3 (queue the rest; reply `503` + `Retry-After` when the queue is full) |
| File resolution | registry lookup by ID only; no path parameters anywhere |
| Filenames sent | base name only, sanitized |
| Headers | no `Server` version; `Cache-Control: no-store` on JSON |
| Logging | never log tokens, PINs or full paths |

### 11.6 Threat table

| Threat | Mitigation |
|---|---|
| Stranger on café Wi-Fi browses my files | PIN/QR session required; sharing is off by default; files are only what I picked |
| Man in the middle on the LAN | TLS + fingerprint pinning (QR = full pin; mDNS = prefix pin; manual = visual code) |
| Brute-forcing the PIN | Rate limit + lockout + PIN rotated per session |
| Path traversal | No paths in the API; registry lookup only |
| Malicious filename from host (`../../x`, control chars) | Receiver sanitizes: base name only, strip control chars, limit 255 bytes, keep Unicode |
| Disk-fill attack (v1.1 upload) | Uploads need acceptance; declared size checked against free space; size enforced while streaming |
| Replay of a stolen token | Token bound to device ID + share session; dies when sharing stops |
| Fake announcements (UDP spoofing) | Announcements are only hints; trust comes from the TLS fingerprint |
| Privacy leak via mDNS | Only the display name + random ID are advertised; users can turn off visibility |

---

## 12. Protocol specification (v1)

### 12.1 Conventions

- Base: `https://<host>:<port>/v1`
- JSON, UTF-8, camelCase.
- Headers: `Authorization: Bearer <token>`, `X-LanShare-Version: 1`, `X-LanShare-Device: <deviceId>`.
- Errors always use this shape:

```json
{ "error": { "code": "PIN_INVALID", "message": "The PIN is incorrect.", "retryAfter": null } }
```

### 12.2 Endpoints

| Method | Path | Auth | Purpose |
|---|---|---|---|
| GET | `/v1/info` | none | Device info and capabilities |
| POST | `/v1/session` | none | Exchange a PIN / QR token for a session token |
| DELETE | `/v1/session` | token | End my session |
| GET | `/v1/files` | token | List shared files |
| HEAD | `/v1/files/{id}` | token | Metadata headers (size, ETag) |
| GET | `/v1/files/{id}` | token | Download (supports `Range`, `If-Range`) |
| GET | `/v1/files/{id}/hash` | token | SHA-256 when ready (`202` while computing) |
| GET | `/v1/events` | token | (P1) server-sent events: files changed, kicked, stopping |
| POST | `/v1/uploads` | token | (v1.1) request to send files → pending |
| PUT | `/v1/uploads/{uploadId}/{fileId}` | token | (v1.1) upload a file body (Range-resumable via `Content-Range`) |

#### `GET /v1/info` → 200

```json
{
  "protocol": "lanshare", "version": 1, "minVersion": 1,
  "deviceId": "3f2b…", "name": "Pixel 8", "os": "android", "appVersion": "0.2.0",
  "fingerprint": "base64url…",
  "sharing": true, "needsPin": true, "requiresApproval": false,
  "capabilities": ["download", "range", "hash", "events"]
}
```

#### `POST /v1/session`

```json
// request
{ "method": "pin", "pin": "482913",
  "client": { "deviceId": "a91c…", "name": "iPhone 15", "os": "ios", "version": 1 } }
// 201
{ "token": "…", "expiresAt": "2026-12-05T18:00:00Z", "permissions": ["list", "download"] }
```

Errors: `400 BAD_REQUEST`, `401 PIN_INVALID`, `401 QR_TOKEN_INVALID`, `403 APPROVAL_DENIED`, `409 NOT_SHARING`, `426 VERSION_UNSUPPORTED`, `429 TOO_MANY_ATTEMPTS` (+ `retryAfter`).

#### `GET /v1/files` → 200

```json
{
  "shareId": "s_8d1…",
  "files": [
    { "id": "f_Qm9…", "name": "slides.pdf", "size": 10485760, "mimeType": "application/pdf",
      "modifiedAt": "2026-12-05T10:00:00Z", "etag": "\"f_Qm9-10485760-1733392800\"",
      "sha256": "…or null while computing", "category": "document" }
  ]
}
```

#### `GET /v1/files/{id}`

- No `Range` → `200`, `Content-Length`, `ETag`, `Accept-Ranges: bytes`, `Content-Type`, `Content-Disposition: attachment; filename*=UTF-8''…`
- `Range: bytes=N-` (+ `If-Range: <etag>`) → `206` + `Content-Range: bytes N-(size-1)/size`
- ETag changed while `If-Range` was sent → `200` full body (the client must notice the status and restart)
- Range not satisfiable → `416`
- Removed from share → `410 FILE_GONE`; unknown → `404 FILE_NOT_FOUND`
- Busy → `503 SERVER_BUSY` + `Retry-After: 5`

### 12.3 Versioning rules

- `version` is an integer. Clients send theirs; hosts accept `minVersion ≤ client ≤ version`.
- Only **add** fields within a version. Removing or changing meaning requires `v2`, with `/v2/` routes living alongside `/v1/` for one release.
- Unknown JSON fields are ignored by both sides.

### 12.4 Error code catalog

`BAD_REQUEST, UNAUTHORIZED, TOKEN_EXPIRED, PIN_INVALID, QR_TOKEN_INVALID, TOO_MANY_ATTEMPTS, APPROVAL_DENIED, KICKED, NOT_SHARING, FILE_NOT_FOUND, FILE_GONE, FILE_CHANGED, RANGE_INVALID, SERVER_BUSY, VERSION_UNSUPPORTED, UPLOAD_REJECTED, INSUFFICIENT_STORAGE, INTERNAL`

Each code maps to a user message (§19).

---

## 13. Transfer engine

### 13.1 Queue

- Global queue, FIFO, with per-transfer priority (user can "Download next").
- Concurrency: **3 downloads total** on the client (setting: 1–5). On the host, **3 served** at a time; more requests queue (up to 20), then `503`.
- One `DownloadTask` per file. Each owns its `PeerClient` stream, partial file handle, hasher and progress meter.

### 13.2 Download algorithm

```
1. Pre-flight
   - free space ≥ size + 50 MB margin?  else Failed(INSUFFICIENT_STORAGE)
   - choose partial path: <appSupport>/partials/<transferId>.partial
   - persist Transfer row (Queued → Connecting)
2. Request
   - from = existing partial length (0 if none)
   - GET /v1/files/{id}, headers: Range: bytes=from- , If-Range: <etag>  (only if from > 0)
   - 206 → append; 200 while from > 0 → truncate partial, from = 0
3. Stream
   - response.stream → hasher.add(chunk) → sink.add(chunk)   (backpressure: await sink.flush every 4 MB)
   - progress: bytes += chunk.length; emit at most every 250 ms
   - persist transferred_bytes every 2 s / 8 MB
4. Finish
   - received == size? else Interrupted
   - Verifying: compare hasher digest with sha256 (from the list, or GET /hash; wait up to 30 s for 202→200)
     - match → FileSink.commit(partial, name) → Completed
     - mismatch → VerifyFailed (keep partial for one retry from 0, then delete)
     - hash unavailable → Completed with flag "size-verified only"
```

**Resume with hashing:** when resuming from N bytes, first feed the existing N bytes of the partial through the hasher (in the hasher isolate), then continue streaming. This keeps the "hash while writing" guarantee.

### 13.3 Retry policy

| Failure | Behavior |
|---|---|
| Connection reset / timeout during stream | Interrupted → auto-retry 3× (2 s, 5 s, 15 s) if the network is up; then wait for a network change |
| 503 SERVER_BUSY | Requeue after `Retry-After` |
| 401 TOKEN_EXPIRED | Ask for the PIN again (or reuse the QR token), then resume |
| 410 / 404 | Failed, no retry |
| 416 | Delete partial, restart from 0 once |

### 13.4 Speed and time left

- Speed = exponential moving average over 1 s samples (α = 0.3).
- Time left = remaining / speed. Hide it until 3 samples exist; show "—" if speed is below 10 KB/s.
- Host shows per-receiver speed and total upload speed.

### 13.5 Host side serving

- `FileSource.openRead(start, end)` is piped straight into the shelf `Response` body (a stream; no buffering of the whole file).
- Count active streams. Release the slot when the stream finishes, errors, or the client disconnects (listen for `onCancel`).
- Hashing: on share start, enqueue every file to the hasher isolate (one at a time, smallest first). Results go into the registry and the database.
- File changed check: before serving, compare current size + modified time with the registered ones. On change → new ETag, re-hash, and in-flight `If-Range` resumes get a `200` restart.

### 13.6 Cleanup

| Item | Rule |
|---|---|
| Interrupted partials | Kept 24 h, then deleted (Expired) |
| Cancelled | Delete immediately |
| On app start | Scan `partials/`; delete orphans with no database row; mark rows whose partial is missing as Failed |
| Android `file_picker` cache copies | Delete after sharing stops (see §14.1) |
| History rows | Keep the last 500 or 90 days (setting) |

---

## 14. File sources and destinations

### 14.1 Sources (what the host shares)

| Platform | How the user picks | What we get | Notes |
|---|---|---|---|
| Android | `file_picker` / system picker / share sheet | Usually a **cached copy** path; content URI underneath | **(fix)** Copying a 4 GB video = 4 GB of extra storage and time. **Spike:** open the content URI natively (`contentResolver.openFileDescriptor`) and stream it into Dart (e.g. read `/proc/self/fd/<fd>` from dart:io, or an EventChannel). Fallback: allow the copy, but check free space first and clean up afterwards. |
| iOS | Document picker / Photos / share extension | File URL in the app's tmp/Inbox, or a security-scoped URL | Start/stop security-scoped access around reads. Photos: export to temp first (Live Photos/HEIC: share the original). |
| macOS/Windows | File dialog / drag-and-drop | Real path | Simplest; good for development. |

`FileSource` hides these differences (§8.3).

### 14.2 Destinations (where downloads go)

| Platform | MVP | v1.0 |
|---|---|---|
| Android | `getExternalStorageDirectory()/LanShare` (app-specific, no permission needed) + Open/Share buttons | **MediaStore Downloads/LanShare** (visible in the Files app; no permission needed on Android 10+) via a small platform channel or a MediaStore package |
| iOS | App Documents dir, with `UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace` → visible under "On My iPhone › LanShare" in the Files app | + "Save to Photos" for images/videos |
| Desktop | `Downloads/LanShare` | User-selectable folder |

### 14.3 Filename rules (receiver)

1. Take the base name only (strip `/`, `\`, and `..` sequences).
2. Remove control chars and `<>:"|?*`. Trim dots and spaces at the ends.
3. Keep Unicode (Bangla, emoji, etc.). Normalize to NFC.
4. Cap at 200 bytes, keeping the extension.
5. Empty after cleaning → `file_<shortId>`.
6. Conflict → per the policy setting: rename `name (1).ext` (default) / ask / overwrite.

### 14.4 Storage edge cases

| Case | Behavior |
|---|---|
| Zero-byte file | Allowed; completes instantly; no Range |
| Not enough space | Checked before start; message shows needed vs free |
| Disk fills mid-transfer | Write error → Failed(INSUFFICIENT_STORAGE), partial kept for resume after freeing space |
| Sender deletes the file | `410` → "The sender removed this file" |
| Sender edits the file mid-share | New ETag; resumes restart from 0, with a note |
| Hidden / system files | Not offered by the picker; not shared in folder mode (v2) |
| Very large files (>4 GB) | Supported (64-bit sizes everywhere; test with 8 GB) |

---

## 15. Local database

Drift (SQLite). Migrations are versioned from day one.

```text
devices
  id TEXT PK                -- remote deviceId
  name TEXT
  os TEXT
  fingerprint TEXT          -- full, base64url
  trusted INTEGER (0/1)     -- v1.1
  last_seen_at INTEGER
  last_addresses TEXT       -- JSON list "ip:port"

shared_files                -- host side; rows live for one share session (+history)
  id TEXT PK                -- opaque fileId
  share_id TEXT
  name TEXT
  size INTEGER
  mime_type TEXT
  source_ref TEXT           -- path / content URI / bookmark (never sent over the network)
  modified_at INTEGER
  etag TEXT
  sha256 TEXT NULL
  created_at INTEGER

share_sessions              -- host side
  id TEXT PK
  started_at INTEGER
  ended_at INTEGER NULL
  pin_hash TEXT             -- not the PIN itself
  qr_token_hash TEXT
  expires_at INTEGER NULL

client_sessions             -- host side: who connected
  id TEXT PK
  share_id TEXT
  peer_id TEXT
  token_hash TEXT
  permissions TEXT          -- JSON
  created_at INTEGER
  revoked_at INTEGER NULL

transfers                   -- both directions
  id TEXT PK
  direction TEXT            -- 'download' | 'upload' | 'serve'
  peer_id TEXT
  file_id TEXT
  file_name TEXT
  total_bytes INTEGER
  transferred_bytes INTEGER
  status TEXT               -- state machine §7.3
  error_code TEXT NULL
  etag TEXT
  expected_sha256 TEXT NULL
  partial_path TEXT NULL
  final_path TEXT NULL
  verified INTEGER (0/1)
  created_at INTEGER
  updated_at INTEGER
  completed_at INTEGER NULL
```

Indexes: `transfers(status)`, `transfers(created_at)`, `devices(last_seen_at)`.

Secrets (private key) live in **secure storage**, not SQLite. PINs and tokens are stored only as hashes.

---

## 16. Android specifics

### 16.1 Manifest

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>
<uses-permission android:name="android.permission.ACCESS_WIFI_STATE"/>
<uses-permission android:name="android.permission.CHANGE_WIFI_MULTICAST_STATE"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>          <!-- 13+ -->
<uses-permission android:name="android.permission.CAMERA"/>                      <!-- QR, requested on use -->
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>          <!-- Phase 6 -->
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_DATA_SYNC"/><!-- or another type; see 16.2 -->
<uses-permission android:name="android.permission.WAKE_LOCK"/>
```

- **Not needed:** location (we don't read the SSID; if we ever show it, ask then), storage permissions (app-specific dir + MediaStore).
- Because we use HTTPS with our own pinning in Dart, no cleartext `network_security_config` is needed.

### 16.2 Foreground service (Phase 6)

- Starts when sharing starts or when downloads are active; stops when both are idle.
- Notification: "Sharing 3 files · 2 receivers" / "Receiving slides.pdf 45%" with **Stop** / **Cancel** actions.
- **Service type:** Android 14+ requires one. `dataSync` gets a daily runtime limit on Android 15+. Evaluate `dataSync` vs `connectedDevice` (check its permission prerequisites) in a spike. Handle the timeout callback by pausing gracefully. Google Play requires a declaration of foreground service use (with a video) at release.
- Implementation: `flutter_foreground_task`, or a small native service if its lifecycle handling isn't enough.
- Battery: offer to open battery-optimization settings **only** after we detect the process was killed during a transfer.

### 16.3 Other

- **MulticastLock** acquired during discovery and released after.
- **Hotspot:** test both roles. Some OEM hotspots isolate clients; record findings in the device matrix (§22.4).
- **Android Go / low RAM:** concurrency default 2.

---

## 17. iOS specifics

### 17.1 Info.plist

```xml
<key>NSLocalNetworkUsageDescription</key>
<string>LanShare uses your local network to find nearby devices and send files directly to them.</string>
<key>NSBonjourServices</key>
<array><string>_lanshare._tcp</string></array>
<key>NSCameraUsageDescription</key>
<string>Scan a QR code to connect to a nearby device.</string>
<key>UIFileSharingEnabled</key><true/>
<key>LSSupportsOpeningDocumentsInPlace</key><true/>
```

Plus a **Privacy Manifest** (`PrivacyInfo.xcprivacy`) declaring any required-reason APIs used (e.g. file timestamps).

### 17.2 Local Network permission

- The system prompt appears on the first local network activity. There's no API to read its status.
- Show our explanation screen first, then start a Bonjour browse to trigger the prompt.
- Detect denial heuristically: browse returns nothing **and** a connect to a known peer fails with a "no route / denied" style error → show "Allow Local Network in Settings › LanShare" with a button.

### 17.3 No UDP broadcast

- Raw multicast/broadcast sockets need the `com.apple.developer.networking.multicast` entitlement, which requires a request to Apple and their approval. **v1 does not depend on it:** mDNS via Bonjour works without it.
- Apply for it anyway in Phase 4 if UDP proves valuable on Android.

### 17.4 Background

- While hosting, keep the screen on (`wakelock_plus`) and show "Keep LanShare open while sharing".
- On background: the server will be suspended. Clients see an interruption and resume when the host returns.
- Receiving in the background: not in v1. Later, evaluate `beginBackgroundTask` to finish an almost-done file.

---

## 18. UI and UX

### 18.1 Principles

- **Always show network state:** a small header chip — "Wi-Fi · local network OK", "Hotspot", "No local network".
- **Say what's happening, in plain words.** Never "Error 0x…".
- One primary action per screen.
- Works offline, so no spinners waiting on the internet.
- Respect the boilerplate's theme and widgets. Support light/dark and large text. Layout must hold for long names.

### 18.2 Screens

| Screen | Contents | Empty / error states |
|---|---|---|
| **Nearby** | Network chip; device cards (avatar by OS, name, state chip, "Sharing" badge); actions: Scan QR, Enter IP; pull to refresh | "Looking for devices…" (animated) → after 10 s the "Can't find it?" card; "No local network" with a settings button |
| **PIN sheet** | 6-box PIN input, device name + short fingerprint code | Wrong PIN (attempts left); locked (countdown) |
| **Device files** | Header (device, connected state); category tabs; list with checkboxes; total of selected; "Download (n)" | "This device isn't sharing anything"; "Sharing stopped" |
| **Share** | Pick files button; review list (remove); total size; Start sharing | — |
| **Sharing** | PIN (big), QR, address + copy; receivers list with progress; Add files; Stop | "Waiting for someone to connect"; network lost banner |
| **Transfers** | Active (progress, speed, ETA, pause/cancel); History (filters: received/sent, completed/failed) | "No transfers yet" |
| **Transfer detail** | File, peer, size, times, verified ✓/size-only, error reason, Open / Share / Retry / Delete | — |
| **Settings** | See §20 | — |
| **Network diagnostics** | See §23 | — |

### 18.3 Microcopy (examples)

| Situation | Text |
|---|---|
| No peers after 10 s | "Can't see anyone yet. Make sure you're on the same Wi-Fi, or ask the sender to show their QR code." |
| Isolation suspected | "This network doesn't let devices talk to each other. Turn on a hotspot on one phone and connect the other one to it." |
| Fingerprint changed | "This device's security code changed since last time. If you didn't reset LanShare on that device, don't connect." |
| Storage full | "Not enough space. Needs 1.2 GB, you have 800 MB free." |
| Sender stopped | "Pixel 8 stopped sharing. Your progress is saved for 24 hours." |

### 18.4 Accessibility and localisation

- All strings in ARB files from the start (English first; Bangla is an easy win).
- Semantic labels on icons; progress announced at 25% steps.
- Minimum tap target 48 dp.

---

## 19. Error catalog and user messages

| Code | Where | User message | Recovery |
|---|---|---|---|
| `NO_LAN` | local | "Connect to Wi-Fi or turn on hotspot to share." | Open settings |
| `PEER_UNREACHABLE` | local | "Can't reach {name}. It may have left the network." | Retry |
| `ISOLATION_SUSPECTED` | local | (see §18.3) | Hotspot tip |
| `FINGERPRINT_MISMATCH` | local | (see §18.3) | Block / details |
| `PIN_INVALID` | server | "Wrong PIN. {n} tries left." | Re-enter |
| `TOO_MANY_ATTEMPTS` | server | "Too many tries. Try again in {s} s." | Countdown |
| `APPROVAL_DENIED` | server | "{name} declined your request." | — |
| `KICKED` | server | "{name} disconnected you." | — |
| `NOT_SHARING` | server | "{name} isn't sharing right now." | — |
| `TOKEN_EXPIRED` | server | "Session ended. Enter the PIN again." | PIN sheet |
| `FILE_GONE` | server | "The sender removed this file." | — |
| `FILE_CHANGED` | server/local | "The file changed on the sender. Download again?" | Restart |
| `SERVER_BUSY` | server | (silent requeue; shows "Waiting for sender…") | Auto |
| `VERSION_UNSUPPORTED` | server | "{name} uses a different LanShare version. Update both apps." | Store link |
| `INSUFFICIENT_STORAGE` | local | (see §18.3) | Free space, Resume |
| `VERIFY_FAILED` | local | "The file was damaged in transfer. Download again?" | Retry |
| `INTERNAL` | any | "Something went wrong. Please try again." + "Copy details" for logs | Retry |

Every exception reaching the UI is an `AppException(code, params)`. Unknown exceptions are logged and mapped to `INTERNAL`.

---

## 20. Settings

| Group | Setting | Default |
|---|---|---|
| Device | Display name | Model name |
| Device | Visible to nearby devices | On |
| Device | Reset identity | — |
| Sharing | Require approval for each receiver | Off |
| Sharing | Auto-stop sharing after | 1 hour |
| Sharing | Max simultaneous receivers | 3 |
| Receiving | Save location | Downloads/LanShare |
| Receiving | If file exists | Rename |
| Receiving | Simultaneous downloads | 3 |
| Receiving | Auto-resume interrupted downloads | On |
| Security | Trusted devices list (v1.1) | — |
| History | Keep history for | 90 days |
| Advanced | Server port | Auto (47213) |
| Advanced | Use UDP discovery (Android) | On |
| Advanced | Network diagnostics | — |
| About | Version, licenses, privacy policy | — |

---

## 21. Non-functional requirements

| Area | Target |
|---|---|
| Discovery time (home Wi-Fi) | Peer visible ≤ 3 s (p90) |
| Connect (tap → file list) | ≤ 1.5 s on the same network |
| Throughput | ≥ 70% of a plain `iperf`-style TCP baseline on the same devices/network; ≥ 15 MB/s on a 5 GHz Wi-Fi 5 router between modern phones |
| Memory | Host and client RSS growth < 50 MB during a 4 GB transfer |
| CPU / heat | No UI jank (frames < 16 ms at p95) during a transfer at full speed |
| Concurrency | Host serves 3 + queues 20 without crashing on a 3 GB RAM phone |
| Reliability | 100 consecutive 1 GB transfers with 0 corrupted files (hash checked) |
| Resume | Any interruption ≥ 1 MB in resumes without re-downloading the received bytes |
| Battery | 1 GB transfer uses < 3% battery on a mid-range phone |
| Startup | Cold start to Nearby < 2 s |
| Privacy | No network traffic outside the LAN, ever (verify with a proxy/firewall test) |

---

## 22. Testing strategy

### 22.1 Unit tests

- Interface selector (fixtures of real interface lists from many phones).
- Filename sanitizer (traversal, Unicode, length, reserved names).
- Range header parsing / `Content-Range` building / ETag logic.
- Token service (generation, hashing, expiry, binding).
- PIN rate limiter (time-mocked).
- Transfer state machine (every transition, including illegal ones).
- Speed and time-left calculator.
- Peer list merger (sources, stale removal, duplicate names).

### 22.2 Integration tests (in one process, loopback)

- Start `LocalServer` + `PeerClient` on 127.0.0.1 with real TLS.
- Scenarios: list, download, Range resume, ETag change → 200, 410, 416, 503 + queue, token expired, wrong PIN lockout, kick mid-stream, client disconnect frees the slot, 3 parallel + 1 queued, zero-byte file, 2 GB sparse file.
- Fault injection: a proxy that drops the connection at byte N, throttles speed, or corrupts one byte (must end in VerifyFailed).

### 22.3 Device tests (manual + `integration_test`)

Use the 60-item checklist from the ChatGPT blueprint as the test plan (network, discovery, file, transfer, security, OS). Track it in a spreadsheet with device × scenario.

### 22.4 Device / network matrix (minimum)

| Devices | Networks |
|---|---|
| Samsung (One UI), Xiaomi (HyperOS/MIUI), Pixel, one Android Go device, iPhone (current iOS), iPhone (iOS −1), one Mac | Home router 2.4 GHz + 5 GHz, router with no internet, Android hotspot, iPhone hotspot, a network with client isolation (most routers can enable "AP isolation" → use it as a test bed), Wi-Fi + VPN |

### 22.5 Security tests

- Try path traversal, a huge JSON body, a header flood, 1000 PIN guesses, a replayed token after stop, a wrong-certificate MITM (e.g. mitmproxy on the LAN) → the client must refuse.

### 22.6 CI

- On every push: `flutter analyze`, `dart format --set-exit-if-changed`, unit + integration tests (desktop/Linux runner for loopback TLS), Android debug build.
- Nightly / on tag: iOS build, Android release build.

---

## 23. Diagnostics and logging

- **Network diagnostics screen** (Settings › Advanced):
  - All interfaces with name, IP, prefix, and which one was selected and why.
  - mDNS: registered? browse running? peers seen.
  - UDP: last burst sent, replies received.
  - "Test connection to IP:port" → TCP connect, TLS handshake, `/v1/info` timing.
  - Result verdict: OK / multicast blocked / isolation suspected.
- **Logs:** a ring buffer file (last 2 MB). Levels: debug/info/warn/error. **Never log** tokens, PINs, private keys or full source paths. "Export logs" through the share sheet for bug reports.
- No analytics or crash reporting in v1 (privacy promise). Optional, opt-in crash reporting later.

---

## 24. Packages

Starting candidates. Each must be validated in its phase's spike.

| Need | Package | Phase | Notes |
|---|---|---|---|
| HTTP server | `shelf`, `shelf_router` | 1 | + `dart:io` `HttpServer.bindSecure` |
| HTTP client | `dart:io HttpClient` (or `dio` with a custom adapter) | 1 | Per-peer `badCertificateCallback` for pinning |
| Cert generation | `basic_utils` / `pointycastle` | 1 | Spike first |
| Secure storage | `flutter_secure_storage` | 2 | Private key |
| mDNS | `bonsoir` | 4 | Register + browse |
| Network info | `network_info_plus`, `connectivity_plus`, `dart:io NetworkInterface` | 1–4 | |
| File pick | `file_picker` | 2 | Watch Android copy behavior (§14.1) |
| Paths | `path_provider`, `path` | 1 | |
| Hashing | `crypto` (streaming `sha256`) | 3 | Run in an isolate |
| DB | `drift`, `drift_flutter` / `sqlite3_flutter_libs` | 3 | |
| State | `flutter_bloc` (or the boilerplate's choice) | 2 | |
| DI | `get_it` (or the boilerplate's choice) | 2 | |
| QR | `qr_flutter`, `mobile_scanner` | 4 | |
| Open files | `open_filex` | 2 | |
| Share in/out | `share_plus`, `receive_sharing_intent` | 5 | |
| Foreground service | `flutter_foreground_task` | 6 | |
| Keep awake | `wakelock_plus` | 5 | iOS hosting |
| Device name | `device_info_plus` | 2 | |
| IDs | `uuid` | 1 | |
| Localization | `flutter_localizations` + `intl` | 5 | |

---

## 25. Roadmap: phases, tasks, exit criteria

Estimates assume one developer working full time. Adjust them to your pace. Validate risky things first.

### Phase 0: Project setup (2–3 days)

- [ ] Create branch `usa-network` in `boilerplate`; read the boilerplate conventions (structure, state, DI, lint).
- [ ] Add the folder skeleton from §8.2 and the `protocol/` DTOs with JSON serialization.
- [ ] Lints, formatting, CI (analyze + test + Android build).
- [ ] Enable the macOS desktop target for development.
- [ ] Commit this plan as `docs/PLAN.md`.

**Exit:** CI green on an empty skeleton; app runs on Android + macOS.

### Phase 1: Network proof (1 week) — *riskiest first*

- [ ] Cert generation + `bindSecure` spike (Dart only).
- [ ] Minimal server: `/v1/info`, `/v1/files`, `/v1/files/{id}` (one hard-coded file, Range support).
- [ ] Minimal client with fingerprint pinning; a debug screen to "Enter IP" and download to app storage.
- [ ] Interface selector v1 + show own IP.
- [ ] Test matrix: Mac ↔ Android on home Wi-Fi, no-internet router, Android hotspot (both roles), iPhone hotspot, isolated network.

**Exit:** a 1 GB file transfers over HTTPS, verified by manual hash, across all networks above except the isolated one; the isolated network fails with a timeout (documented). Record throughput numbers.

### Phase 2: Protocol core and sessions (1.5–2 weeks)

- [ ] Shared-file registry (opaque IDs, ETag); real file picking on Android/macOS.
- [ ] `FileSource` implementations; **Android content-URI streaming spike** (§14.1) → decide copy vs stream.
- [ ] Session: PIN + QR token, token hashing, auth middleware, rate limiter, error format (§12).
- [ ] Identity service with secure storage.
- [ ] Minimal UI: Share → Sharing screen (PIN/address), Manual IP → PIN → File list → Download.
- [ ] Unit + loopback integration tests for all of the above.

**Exit:** two devices share and download real files with PIN auth; all §11.5 server controls are active and tested.

### Phase 3: Transfer engine (2 weeks)

- [ ] Drift DB + `transfers` table + migrations.
- [ ] Queue, concurrency limits (both sides), 503 + Retry-After.
- [ ] Streaming with backpressure, progress, speed/time left.
- [ ] Hasher isolate (host lazy hashing; client hash-while-writing; resume re-hash).
- [ ] Resume with Range/If-Range; partials; cleanup on start; retry policy.
- [ ] `FileSink` (app dir for now), filename sanitizer, conflict policy.
- [ ] Fault-injection integration tests (§22.2).

**Exit:** NFRs for memory, reliability (100 × 1 GB, 0 corrupt) and resume are met on two real phones.

### Phase 4: Discovery (1.5 weeks)

- [ ] bonsoir advertise + browse with the TXT record; MulticastLock on Android.
- [ ] UDP discover/announce (Android/desktop).
- [ ] Peer merger + stale handling; Nearby screen.
- [ ] QR generate + scan; full-fingerprint pinning via QR.
- [ ] Network monitor + re-advertise/rediscover on change; isolation detection (§9.3); "Can't find it?" card.
- [ ] iOS: first build; Info.plist keys; check mDNS iOS ↔ Android both ways.

**Exit:** devices appear in ≤ 3 s on home Wi-Fi (Android ↔ Android, Android ↔ iOS, ↔ Mac); the isolated network shows the right message; IP change during sharing recovers without user action.

### Phase 5: Full app UI (2 weeks)

- [ ] Onboarding, Nearby, Device files (categories, multi-select), Share, Sharing (receivers, kick, add files), Transfers (active/history/detail), Settings, Network diagnostics.
- [ ] Error catalog mapping (§19); microcopy; ARB strings.
- [ ] Share-sheet entry (Android intent, iOS share extension: iOS can follow later in this phase).
- [ ] Light/dark, large text, accessibility pass.
- [ ] Optional P1: approval mode, share expiry, `/v1/events` (SSE) for live updates.

**Exit:** a non-technical tester completes S1–S10 without help.

### Phase 6: Platform hardening (2 weeks)

- [ ] Android foreground service (type decision, notification actions, timeout handling).
- [ ] MediaStore Downloads sink (Android); Files-app visibility (iOS).
- [ ] iOS: keep-awake while hosting, Local Network denial detection, suspension → interruption → resume.
- [ ] Process-death recovery (resume after restart); battery-optimization hint.
- [ ] Full device/network matrix run (§22.4) + the 60-item checklist.
- [ ] Performance profiling against the NFRs (§21).

**Exit:** checklist ≥ 95% pass; no open P0/P1 bugs.

### Phase 7: Beta and release (1–2 weeks)

- [ ] Closed beta (Play internal testing / TestFlight) with 10–20 users across different networks.
- [ ] Privacy policy (no data collected; local only), store listing, screenshots.
- [ ] Play foreground-service declaration; iOS privacy manifest; review notes explaining local networking.
- [ ] Fix the beta findings; release **Android v1.0**, then **iOS v1.0**.

**Totals:** about 12–14 weeks to Android v1.0; iOS v1.0 about 2–3 weeks after.

### After v1.0

| Release | Content |
|---|---|
| v1.1 | Send-to-device (uploads with acceptance), trusted devices (mutual TLS), text/clipboard sharing |
| v1.2 | Browser download page, macOS + Windows releases |
| v2.0 | Folder sharing, optional iOS multicast entitlement, maybe Wi-Fi Direct; evaluate remote relay |

---

## 26. Risk register

| ID | Risk | Likelihood | Impact | Mitigation | Phase checked |
|---|---|---|---|---|---|
| R1 | iOS multicast entitlement needed for UDP | Certain | Medium | Don't use UDP on iOS; mDNS + QR | 4 |
| R2 | Dart TLS + self-signed cert generation harder than expected | Medium | High | Spike on day 1–2; fallback: plain HTTP + per-session encryption only for MVP **with a documented plan to add TLS before release** | 1 |
| R3 | Android `file_picker` copies large files | High | Medium | Content-URI streaming spike; free-space checks | 2 |
| R4 | OEM hotspots isolate clients | Medium | Medium | Matrix testing; host on the hotspot owner as default advice | 1, 6 |
| R5 | Foreground service rules / Play declaration rejected | Medium | High | Choose the type carefully; keep foreground-only usable without it | 6 |
| R6 | iOS suspends the host server | Certain | Medium | Keep awake + honest UI + resume | 4, 6 |
| R7 | Throughput too low in Dart I/O | Low–Med | Medium | Profile; bigger chunks; move the engine to an isolate; native I/O last resort | 3 |
| R8 | mDNS flaky across Android ↔ iOS | Medium | Medium | UDP (Android) + QR fallback; diagnostics screen | 4 |
| R9 | Interface naming differs by OEM → wrong IP advertised | Medium | Medium | Advertise all eligible IPs; client races them; collect data via diagnostics | 1, 4 |
| R10 | Scope creep (folders, sync, relay) | High | High | Frozen decisions (§2); every new idea goes to "After v1.0" | all |

---

## 27. Release and store compliance

- **Privacy:** the app collects nothing. The privacy policy says so plainly. Google Play Data safety: "No data collected/shared". Apple App Privacy: "Data Not Collected".
- **Google Play:** foreground-service type declaration with justification + video; target the latest API level.
- **App Store:** review notes explain the local-network use and how to test it with two devices (offer a demo video); the Local Network usage string must be clear.
- **Licenses:** an open-source licenses screen (`showLicensePage`).
- **Versioning:** SemVer for the app; the protocol version is separate (integer).

---

## 28. Open questions

1. Final product name and app ID (this affects the mDNS service type, so decide before Phase 4).
2. Does the boilerplate dictate state management, DI, routing or theming? (Adapt §8 after reading it.)
3. Minimum Android version (suggest API 24 / Android 7.0) and minimum iOS version (suggest iOS 15).
4. Is Bangla localisation needed in v1.0?
5. Is the "browser download page" (v1.2) important enough to move earlier? It helps adoption a lot in classrooms.
6. Monetization (none / ads / paid pro)? This affects the privacy promise. Recommendation: none or a one-time pro unlock, **no ad SDKs** (they'd break the "no data collected" promise).

---

## 29. First two weeks on `usa-network`

**Week 1 (Phase 0 + start of Phase 1)**

| Day | Tasks |
|---|---|
| 1 | Create the branch; read the boilerplate; add the folder skeleton + `docs/PLAN.md`; CI |
| 2 | Spike: generate a self-signed cert in Dart, `bindSecure`, call it from `curl -k` and from a pinned Dart client |
| 3 | `/v1/info` + `/v1/files` + `/v1/files/{id}` with Range; DTOs in `protocol/` |
| 4 | Interface selector v1; a debug screen showing own IPs; "Enter IP → download" on the client |
| 5 | Run the network matrix with Mac + 1–2 Android phones; write the results into `docs/network-tests.md` |

**Week 2 (rest of Phase 1 + start of Phase 2)**

| Day | Tasks |
|---|---|
| 6 | 1 GB / 4 GB tests; measure throughput and memory; fix streaming/backpressure issues |
| 7 | Shared-file registry with opaque IDs + ETag; real file picking |
| 8 | Android content-URI streaming spike → decision recorded in the plan |
| 9 | Session endpoint: PIN + QR token, auth middleware, error format |
| 10 | Rate limiter + loopback integration tests; Phase 1 exit review |

**Definition of done for every task:** code + tests + `flutter analyze` clean + a short note in the PR / commit about what was verified on which device.
