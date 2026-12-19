# Lenovo Smart Display M10 + LANovo — field notes

**繁體中文：[README.zh-TW.md](README.zh-TW.md)**

Working notes, flashing runbook, and helper scripts for turning a **Lenovo Smart Display M10
(ZA4T0001JP / SD-X501F, codename `m10`)** into a local Home Assistant display with
[LANovo](https://github.com/ygelfand/LANovo).

This repository contains documentation and scripts only. It deliberately does **not** include
firmware images, tools, or credentials.

<p align="center">
  <img src="assets/m10-lanovo.webp" alt="Lenovo Smart Display M10 showing the LANovo clock in Traditional Chinese" width="360">
</p>
<p align="center"><em>Lenovo Smart Display M10 running LANovo (SD-X501F firmware, zh-TW interface).</em></p>

## What the device is

| | |
|---|---|
| Model | Lenovo Smart Display M10 (Japanese ZA4T0001JP) |
| Board codename | `m10` — identified by LANovo as **SD-X501F** |
| Panel | 10.1", 1280 × 800 (portrait native 800 × 1280) |
| Touch | `goodix-ts` |
| SoC | Qualcomm msm8x53 (Android Things 8.1, API 27) |

The M10 is **not** the same device as the regular Smart Display 10 (`blueberry`, SD-X701B,
1920 × 1200). Flashing the generic, non-Japanese blueberry Android 8.1 debug firmware works well
enough to boot, but on an M10 it leaves the Goodix touch controller configured for an 800 × 1200
range while the digitizer actually reaches ~1275. LANovo then scales touches against the wrong
maximum, so taps drift more and more toward the edge of the screen. With that firmware the
**camera does not work either** (`mtkcamera: opening 1920x1080@30: the camera refused`), and audio
behaviour can suffer as well.

**Use the device-specific SD-X501F firmware instead:**
[daivietpda/SD-X501F-firmware](https://github.com/daivietpda/SD-X501F-firmware/releases)
(`SD-X501F-5459842-Android8.1-root-slot-A.zip`, build 5459842, SHA-256
`5cfe3aab6a31d8c065edbe6ee542a430e323d1c85ad35ed2b20d461af0df5149`).

## Verified working state

- Bootloader unlocked, AVB unlocked (`avb-locked: 0`), dm-verity disabled
- Android Things 8.1 build **5459842** / Things 1.1.0, `ro.oem.product.model` =
  `Lenovo Smart Display M10`
- Goodix parameters after flashing the correct firmware: `800 1280`
- LANovo 0.0.12: lanovod running, GUI at 1280 × 800, ESPHome native API on port 6053
- Wi-Fi joined, DHCP address on the LAN, Home Assistant can reach the device

## Firmware backup

A copy of the SD-X501F rooted slot A package used for this device is attached to the
[firmware-sd-x501f-v1.1 release](https://github.com/chunchai/lenovo-m10-lanovo/releases/tag/firmware-sd-x501f-v1.1)
of this private repository, together with its SHA-256 checksum. It is third-party firmware
published by [daivietpda](https://github.com/daivietpda/SD-X501F-firmware) and is kept only as a
recovery backup for the device owner. See the release notes for the source, hash and warnings.

## Documents

- **[RUNBOOK.md](RUNBOOK.md)** — the complete re-flash procedure: identifying the model,
  entering fastboot, AVB/bootloader unlock (ATBU challenge-response), flashing the SD-X501F
  images with fastboot, installing LANovo, Home Assistant setup, and the gotchas hit along the way.
- **[STATUS.md](STATUS.md)** — the state of the specific unit that was converted, plus pending
  items (touch/camera/audio verification, Home Assistant permissions).

## Scripts

All scripts take full paths or resolve them from the repository; they never contain credentials.

- `scripts/check-device.ps1` — prints model, panel mode, Goodix parameters, LANovo service state
  and IP address over adb.
- `scripts/unlock-atbu.ps1` — performs the AVB challenge-response unlock against the public
  Android Things Unlocker API, then `fastboot flashing unlock`.
- `scripts/flash-sdx501f.ps1` — flashes the 14 `_a` images from the SD-X501F package over fastboot
  and sets slot A active.
- `scripts/install-usb-driver.ps1` — adds the adb/fastboot device-interface GUIDs that Windows
  needs for `18D1:D00D` (the WinUSB driver itself is installed with
  [Zadig](https://github.com/pbatard/libwdi)).

## Traditional Chinese (zh-TW) UI

LANovo 0.0.12 ships en/de/it/nl/vi message catalogues; it has no Traditional Chinese. A `zh-TW.yaml`
catalogue (2,437 strings, aligned to the 0.0.12 libcountertop key set) is kept in
`translations/zh-TW.yaml`. With it added to `libcountertop/pkg/say/messages/` and lanovod rebuilt,
the language picker shows **繁體中文**.

The clock date and AM/PM suffix are formatted by `libcountertop/pkg/display/clockview/reading.go`
(hard-coded English for every language). The upstream rework is language-neutral: the date word
order, weekday/month names and the AM/PM suffix come from the `say` message catalogue
(`clock.reading.date` template over `Weekday`/`Day`/`Month`, `common.day.*`, `common.month.*`,
`clock.reading.am`/`pm`), so zh-TW needs only catalogue entries, not code. The 0.0.12 device
build still uses the earlier `zh*` patch described in `RUNBOOK.md`; see there for the build and
deploy commands.

Voice-command grammar (`.sentence` entries) is deliberately left in English, and the local
voice/time parser in `pkg/voice` has no Chinese language yet.

Upstream PRs:

- https://github.com/ygelfand/libcountertop/pull/39 — the zh-TW message catalogue (branch
  `zh-tw-upstream`, rebased onto main `271f4df`)
- https://github.com/ygelfand/libcountertop/pull/40 — language-neutral clock date and AM/PM
  formatting from the message catalogue (branch `clock-reading-locale`)

Once both are merged, official releases will carry 繁體中文 and survive updates. The two PRs
share the catalogue completeness test, so the second one to land adds the other's zh-TW clock
strings (`1月`…`12月`, `'{{.Month}}{{.Day}}日 {{.Weekday}}'`, `上午`/`下午`).

## Warnings

- Unlocking wipes user data and is at your own risk. Do **not** re-lock AVB while a non-stock
  image is installed.
- The `vbmeta_a` image in the SD-X501F package is not re-signed for the modified system; it is
  only safe on an unlocked device.
- Firmware and third-party tools remain under their own licenses and are not redistributed here.
  LANovo is by [ygelfand](https://github.com/ygelfand/LANovo).

## License

The notes and scripts in this repository are provided under the MIT license (see `LICENSE`).
