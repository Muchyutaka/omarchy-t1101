# T1101 hardware map for the mainline port

This is the board inventory and the closest reference implementation for each
block. Addresses marked **TBD** must be confirmed from the T1101 vendor DT or
the running vendor-kernel sysfs before the board DTS is written.

## SoC

| Item | T1101 | Reference |
| --- | --- | --- |
| SoC | MediaTek MT6789 / MT8781, Helio G99 | Q25 / itel RS4 |
| CPU | 2× Cortex-A76 + 6× Cortex-A55 | Q25 |
| GPU | Mali-G57 MC2 | Q25 Panfrost patches; itel Panfrost |
| PMIC | MT6366 | Q25 / itel |
| Boot chain | stock LK → `boot_a` Android boot image | itel embedded-DTB approach |

## Display

| Item | T1101 | Notes |
| --- | --- | --- |
| Panel | **TBD**: vendor modules include `icnl9951r_fhd_dsi_vdo_hjr_hkc_90hz_x1101` and `jd9366ts_fhd_dsi_vdo_dj_hjc_90hz_x1101` | confirm the installed panel from the vendor DT / `atag,videolfb-lcmname` |
| Resolution | 1200×1920 | panel is 90 Hz capable |
| Interface | DSI0 | vendor `mediatek-drm` |
| Backlight | LED-class `lcd-backlight` | already used by the vendor-kernel image |
| Mainline target | `mediatek-drm` + DSI + panel driver | Q25 DSI handoff patch; itel panel notes |

## Touch and input

| Item | T1101 | Reference |
| --- | --- | --- |
| Touch | Goodix (`goodix,touch`; vendor modules include `gt9886`/`gt9896s`) | itel touch notes; Q25 Synaptics is a different controller |
| Touch bus | **TBD** (I2C/SPI and GPIOs from vendor DT) | confirm before writing DTS |
| Hall cover | `mediatek,hall`, input event `hall_1` | userspace already works on vendor kernel |
| Accelerometer | SC7A20 through `hf_manager` | mainline `st_accel` on Q25 |
| Keys | power/volume via PMIC/GPIO | Q25 keypad references |

## Audio

| Item | T1101 | Reference |
| --- | --- | --- |
| Codec | MT6366 (`mediatek,mt6789-mt6366-sound`, `mt6358codec`) | Q25 audio machine driver |
| Amplifiers | Awinic PA pairs (four channels; vendor `Music` route) | T1101 vendor UCM on `master`; port a mainline codec/amp driver |
| Speaker route | Playback_3/DL3, DACL/DACR, LINEOUT/RCV gains 10 | verified on vendor kernel |
| Microphone | built-in mic works on vendor kernel | validate mainline ACCDET/ADC path |
| Headphone/headset | untested on vendor kernel | include in mainline validation |

## Connectivity

| Item | T1101 | Reference |
| --- | --- | --- |
| Wi-Fi/BT | MT6631 CONNSYS | Q25/itel `wlan_drv_gen4m_6789`, `bt_drv_connac1x`, `wmt_drv`, `conninfra` |
| USB | MUSB device/host, Type-C role switch | Q25 MUSB/PHY patches; T1101 `otg-auto` behavior should be preserved |
| Modem | MT6789 LTE | Q25 ECCCI/DPMAIF work; T1101 modem support is a later phase |

## Power

| Item | T1101 | Reference |
| --- | --- | --- |
| Charger | SouthChip SC8989x | Q25 uses UPM6922; do not copy board wiring |
| Fuel gauge | MT6358/MT6366 GM3.0 gauge | Q25 `q25_mt6358_gauge`; T1101 can start from mainline PMIC gauge |
| Battery | 8000 mAh, nominal 3.85 V | verified from vendor kernel |
| USB-C/PD | TBD | Q25 TCPCI work is a reference only |
| Suspend | untested on vendor kernel | mainline must be validated separately |

## Known differences from Q25

- T1101 is a tablet: 1200×1920 90 Hz, no QWERTY keyboard, different panel and
  touch controller.
- T1101 audio uses Awinic amplifiers, not the Q25 OCA7255.
- T1101 charger is SC8989x, not UPM6922/UPM6722.
- T1101 uses the vendor `mali_kbase` GPU path on the vendor kernel; mainline
  should use Panfrost and a DRM render node.
- T1101 boot/rootfs lives in Main's `userdata` with the existing Omarchy rootfs;
  the mainline port should reuse that rootfs rather than import the Q25 image.

## Still to confirm from the vendor DT

1. Panel compatible/init sequence and DSI timing.
2. Touch controller bus, address, IRQ, reset, and report protocol.
3. Awinic amplifier I2C addresses, reset GPIOs, and supply rails.
4. SC8989x I2C address/IRQ and charger properties.
5. MT6631 CONNSYS EMI address and firmware paths.
6. USB Type-C/role-switch wiring.
