# Network test results

Fill in one row per test. Result: ✅ works / ❌ fails (with error) / ⚠️ partial.

| Date | Sender (device, OS) | Receiver (device, OS) | Network | Result | Speed | Shows in Nearby? | QR works? | Notes |
|---|---|---|---|---|---|---|---|---|
| | | | Home Wi-Fi 5 GHz | | | | | |
| | | | Router without internet | | | | | |
| | | | Android hotspot (sender = hotspot owner) | | | | | |
| | | | Android hotspot (sender = hotspot client) | | | | | |
| | | | iPhone hotspot | | | | | |
| | | | Network with client isolation | | | expected ❌ with the "doesn't let devices talk to each other" advice |
| | | | Wi-Fi + VPN on sender | | | | | |

Nearby: ✅ within 5 s / ⚠️ slow or only after pull-to-refresh / ❌ never
(then the address or QR code must work). Note whether it came from mDNS or UDP
if you can tell (UDP only on Android/desktop).
