# Test results

One installation, 2026-12-16. Small sample: treat it as a field report, not a qualification.

## Setup

- SONOFF Dongle Plus MG24 on a USB 2.0 port (with the included extension), Unraid host, autosuspend off
- `ot-br-posix` e1134a4 in Docker (host networking), radio URL
  `spinel+hdlc+uart:///dev/ttyUSB0?uart-baudrate=460800&tx-power=5` (reported as 4 dBm)
- Thread channel 15, 17 Matter-over-Thread devices (14 Nanoleaf bulbs, mostly 5.1.49, two on 3.5.41; 2 Onvis
  plugs), 16 routers in the mesh, controlled by python-matter-server / Home Assistant
- The OTBR's settings were carried over from a Home Assistant SkyConnect (MG21, RCP 2.7.2) by copying the settings
  file to the new EUI-64's name, so the network, border router address and frame counters were kept

## SONOFF 2.4.4 (`donglepmg24_mg24_openthread_stable_2.4.4_460800.gbl`)

| | |
|---|---|
| RCP crashes (`radio tx timeout` → `RadioSpinelNoResponse`, otbr-agent exits) | 4 |
| When | 52 s after start, about 34 min, 22 s after a restart, and 32 s after another restart |
| Trigger | bursts of traffic: routers re-linking after an OTBR restart, or reading every node's diagnostics |

Each crash took the border router off the network until Docker restarted the container.

## This firmware (SL-OPENTHREAD 3.1.1.0, EUSART, SHA-256 `66b67891…4e83`)

Flashed 21:58 UTC with `universal-silabs-flasher 1.3.0 … flash --profile rts_dtr`. Getting there:

1. Plain `flash` (no profile) could not get SONOFF's 2.4.4 into the bootloader (`device disconnected or in use`).
2. `--profile rts_dtr` entered the bootloader, but the upload failed partway (`UploadError: Received 3
   consecutive failures`), leaving the dongle in its bootloader. SONOFF's image flashed back fine from there.
3. The same `--profile rts_dtr` command with the same file then succeeded.

| Check | Result |
|---|---|
| `ot-ctl rcp version` | `SL-OPENTHREAD/3.1.1.0_GitHub-fb274efe6; EFR32; Dec 16 2026 21:36:17` |
| Network after reflash | same role, extended address, channel and PAN; nothing to change in Home Assistant |
| Devices available | 12/17 after 2 min, 17/17 by 7 min (Matter resubscription backoff) |
| Stress: 5 back-to-back rounds, every node's Thread and General Diagnostics read at once (34 reads per round) | 0 RCP errors (rounds 3–5: 2 reads per round failed at the device level, not the radio) |
| RCP errors / otbr restarts in the first 18 minutes, including the stress test and a 5-minute, 10-sample mesh snapshot | 0 / 0 |
| MAC TX unacked | 0.49% (17 of 3453), during the first 12 minutes while routes settled |

Link quality was the same as SONOFF 2.4.4 at the same TX power, within about 1 dB (median −0.4 dB border router →
node, −1 dB node → border router, over 13–15 links). That is expected: same radio, same power. The firmware is
about stability, not range.

Longer-term results will be added here.
