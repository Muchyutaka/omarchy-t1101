# T1101 mainline Linux port

> **Read first:** [HANDOFF-T1101-MAINLINE.md](../HANDOFF-T1101-MAINLINE.md)
> contains the full state, current boot failure, all test results, artifact
> hashes, QEMU proof, stock-ROM details and next steps.

This branch is a **separate mainline-kernel track** for the TECNO MegaPad 11
(T1101, MT6789/MT8781). It does not replace the known-good vendor-kernel image
on `master`, and nothing on this branch is ready to flash or boot yet.

The goal is a mainline Linux kernel with Panfrost, the MT6789 SoC patch series,
and the T1101 board devices, booted through the existing LK/`boot_a` chain.

Primary base: **itel RS4 Linux 7.3.3**, commit
`89db53fbb9a9fd518bc84b550d39c3dc272567cc`, with the T1101 board layer from
the stock DTB/DTBO. Q25/Advan X1 are reference trees for SoC/driver ideas.

## Status

**Scaffold / porting notes only.** The next deliverables are the T1101 board
devicetree, the adapted kernel patch series, and a build/flash harness.

| Area | Status |
| --- | --- |
| SoC support (MT6789 clocks, pinctrl, IOMMU, SMI, PMIC, cpufreq) | reference patch series identified |
| Board devicetree | milestone 1 DTS compiles and is embedded in the built image |
| Display/DSI panel + 90 Hz modes | disabled for milestone 1; `icnl9951r` driver/timing TODO |
| Touchscreen | disabled for milestone 1; Jadard SPI0 driver TODO |
| Audio (MT6366 + Awinic amplifiers) | disabled for milestone 1; four AW87xxx driver/routing TODO |
| Wi-Fi/BT (MT6631 CONNSYS) | disabled for milestone 1; vendor modules need porting |
| Charger/fuel gauge/USB | disabled/itel charger; SC8950 + gauge TODO; RT1711 enabled |
| Panfrost GPU | enabled in DTS/patch series; untested |
| Boot image / initramfs / rootfs | CI builds `boot-mainline.img` with embedded DTB + minimal initramfs; not booted |

## References

These are the upstream/reference trees this branch is based on:

- <https://github.com/hanxthvy/itel-rs4-linux>
  — itel RS4 (MT6789/MT8781), close-to-mainline 7.3.3, Panel/Touch/Audio/WiFi
  bring-up, embedded-DTB boot trick, extensive subsystem notes.
- <https://github.com/wolf109909/zinwa-q25-linux>
  — Zinwa Q25 (MT6789), Linux 7.3.3, MT6789 SoC patch series, Arch ARM rootfs,
  mainline board DTS, out-of-tree MTK drivers, kernel/flash documentation.
- <https://gitlab.nura.eco/ellyq/mtk_g99-mainline>
  — base MT6789 mainline SoC support used by the Q25 port.

Their licenses are GPL-2.0 unless a file says otherwise. This branch links to
them as references; it does not vendor their trees.

## Important safety rule

Do not flash, wipe, or modify partitions while working on this branch. The
mainline kernel changes `boot_a` and may break recovery/LK; the vendor-kernel
image must remain recoverable from `master`/the existing backups. Testing needs
an explicit boot-slot/recovery plan before anything is written.

## Workspace layout

```
mainline/
  README.md          this file
  hardware.md        T1101 hardware and reference-driver map
  port-plan.md       ordered bring-up plan
  dts/               board devicetree work (not yet present)
  config/            kernel config work (not yet present)
  patches/           adapted patch series (not yet present)
  reference/q25/     imported GPL-2.0 Q25 patch/config reference
  scripts/           reference checkout and FDT dump helpers
```

The reference trees can be checked out locally (gitignored) with:

```sh
mainline/scripts/fetch-references.sh
```

The stock vendor DTB can be inspected without installing `dtc`:

```sh
mainline/scripts/dump-fdt.py work/t1101/vendor_boot_unpacked/dtb
mainline/scripts/dump-fdt.py work/t1101/dtbo.img
```

The vendor-kernel branch remains `master`. The mainline work is intentionally
isolated so a bad kernel experiment cannot silently become the default image.
