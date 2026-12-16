# OpenThread RCP firmware for the SONOFF Dongle Plus MG24

Thread radio (RCP) firmware for the **SONOFF Dongle Plus MG24** (model Dongle-PMG24, EFR32MG24), for use with
an OpenThread Border Router (`ot-br-posix`, Home Assistant's OTBR app, etc.).

It is built with Nabu Casa's [silabs-firmware-builder](https://github.com/NabuCasa/silabs-firmware-builder), using
the same recipe as their Home Assistant Connect ZBT-2 (also an MG24), with this board's pins and crystal.

> Unofficial. Not made or supported by SONOFF/ITEAD, Nabu Casa or Silicon Labs. Flash at your own risk; the
> Gecko bootloader is untouched, so you can always flash SONOFF's firmware back.

## Why

SONOFF's own OpenThread firmware for this dongle (`donglepmg24_mg24_openthread_stable_2.4.4_460800.gbl`,
SL-OPENTHREAD 2.4.4) runs the host UART on **USART0**, which has a 2-byte receive buffer, and the board has no
RTS/CTS flow control. On MG24 a burst of radio activity can overrun that buffer and the RCP stops answering:

```
P-RadioSpinel-: radio tx timeout
Platform------: HandleRcpTimeout() at radio_spinel.cpp: RadioSpinelNoResponse
```

otbr-agent then exits, and the network has no border router until it restarts. This is the MG24 problem Nabu Casa
found and fixed for their own hardware ([#150](https://github.com/NabuCasa/silabs-firmware-builder/issues/150),
[#162](https://github.com/NabuCasa/silabs-firmware-builder/pull/162)). With SONOFF's 2.4.4 on a 17-router mesh it
happened 4 times in our testing, 3 of them in the first 45 minutes, each during a burst of traffic: routers
re-linking after a restart, or reading every node's diagnostics.

This firmware:

- uses **EUSART1** (16-byte FIFO, 512-byte RX buffer) on the same pins, with no flow control
- is built on **Simplicity SDK 2026.6.1** (SL-OPENTHREAD 3.1.1.0) instead of GSDK 4.4 (2.4.4)
- includes Nabu Casa's RCP patches: UART TX bounded wait and drop-on-timeout, and the Green Power RX filter fix
- adds a **hardware watchdog**, and the RCP reports its reset reason to the host
- uses a larger NCP TX buffer (4096) and source-match table (64 children)
- carries GBL metadata, so `universal-silabs-flasher` can identify it

## Download

See [Releases](../../releases). Each release lists the SHA-256, and the build is reproducible (see below).

## Flashing

With [universal-silabs-flasher](https://github.com/NabuCasa/universal-silabs-flasher) (1.3.0 tested). Stop
anything using the serial port first (OTBR, ZHA, Zigbee2MQTT):

```bash
universal-silabs-flasher --device /dev/serial/by-id/usb-SONOFF_SONOFF_Dongle_Plus_MG24_<id>-if00-port0 \
  flash --profile rts_dtr --firmware sonoff_pmg24_openthread_rcp_<version>.gbl
```

`--profile rts_dtr` puts the dongle in its bootloader by pulsing DTR/RTS. That is the reliable way into the
bootloader from SONOFF's 2.4.4 OpenThread firmware, which did not respond to the flasher's Spinel request. From
SONOFF's factory Zigbee (EZSP) firmware a plain `flash --firmware …` also works.

If an upload fails partway (`UploadError: Received 3 consecutive failures`), the dongle stays in its bootloader
and the old app is gone. Just flash again. Once, the identical file and command succeeded on the second try.

To go back to SONOFF's firmware, flash `donglepmg24_mg24_openthread_stable_2.4.4_460800.gbl` (or their Zigbee
image) from [SONOFF's flasher repo](https://github.com/iHost-Open-Source-Project/hassio-ihost-sonoff-dongle-flasher/tree/main/firmware-build)
the same way.

## Border router settings

```
spinel+hdlc+uart:///dev/ttyUSB0?uart-baudrate=460800&tx-power=5
```

- **No `uart-flow-control`**, in any form. RTS/CTS are not wired to the MG24 on this board, and ot-posix enables
  hardware flow control whenever the parameter is present (even `=0`), so otbr-agent fails at `Init()`.
- **TX power:** the firmware's default is 6 dBm (tested here at `tx-power=5`, which the radio reports as 4 dBm).
  Set it in the radio URL (`tx-power=`) so it survives restarts; `ot-ctl txpower` alone does not. The FCC grant for this dongle
  ([2APN5-DONGLEPMG24](https://fccid.io/2APN5-DONGLEPMG24)) covers about 9.6 dBm conducted, so stay at 9 or below
  in the US, whatever "20 dBm" the marketing says.
- **Swapping radios under an existing OTBR:** ot-posix names its settings file after the RCP's EUI-64
  (`/data/thread/0_<eui64>.data` in the Docker image), so a new radio starts with an empty network. Copying the
  old file to the new radio's name, with otbr-agent stopped, keeps the network, the border router's extended
  address, the border agent ID and the frame counters, so devices and Home Assistant need no changes. (Reflashing
  the *same* dongle keeps its EUI-64, so nothing is needed then.)
- Use the included USB extension, keep the dongle away from USB 3 ports, and keep 2.4 GHz Wi-Fi near it at
  20 MHz width.

## Building

Needs git and Docker:

```bash
./build.sh
```

This clones `NabuCasa/silabs-firmware-builder` at a pinned commit, runs its builder image (pinned by digest)
with [`manifests/sonoff_pmg24_openthread_rcp.yaml`](manifests/sonoff_pmg24_openthread_rcp.yaml), and writes the
image to `artifacts/`. The build time embedded in the image is pinned (`BUILD_TIMESTAMP`, UTC), so `./build.sh`
reproduces the released `.gbl` byte for byte; this was checked on two different machines. Set
`BUILD_TIMESTAMP=YYYYMMDDHHmmss` for a new build.

### Board facts

From darkxst's community manifest for this board
([silabs-firmware-builder, SiSDK branch](https://github.com/darkxst/silabs-firmware-builder/blob/SiSDK/manifests/sonoff/dongle_plus_mg24_openthread_rcp.yaml)):

| | |
|---|---|
| SoC | EFR32MG24A020F1024IM40 |
| Host UART | TX PC1, RX PC2, no RTS/CTS |
| Crystal | 38.4 MHz HFXO, CTUNE 128 |
| Bootloader | Gecko Bootloader 2.4.2 (as shipped), app at 0x08006000 |

EUSART1 is used rather than EUSART0 because the pins are on port C.

## Test results

See [TESTING.md](TESTING.md).

## License

Apache-2.0, like silabs-firmware-builder. The firmware image contains Silicon Labs SDK code under Silicon Labs'
own licence terms.
