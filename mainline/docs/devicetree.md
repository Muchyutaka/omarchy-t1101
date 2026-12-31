# Mainline devicetree implementation

Files: `mainline/dts/mt6789-t1101.dts`, `mainline/dts/mt6789.dtsi`,
`mainline/dts/README.md`, `mainline/vendor-dt.md`.

## Source of truth

T1101 stock `vendor_boot` DTB + live `/sys/firmware/devicetree/base` from the
vendor Linux boot. The itel RS4 DTS is only the base; board values are replaced
with T1101 live values as they are verified. Do not copy Q25/Advan board nodes
blindly.

## `/chosen`

```dts
void,dtb = "t1101-m1";
bootargs = "console=tty0 console=ttyGS0 loglevel=7 rdinit=/t1101-init ...";
```

The marker is checked at runtime. `rdinit` deliberately avoids vendor `/init`.
No `ramoops.*` command line: pstore is registered from DT only.

## Memory / reserved memory

- `/memory@40000000`: `0x40000000` + `0x200000000` (8 GiB), confirmed live
  (`/proc/iomem` to `0x23fffffff`, MemTotal ~7.44 GiB after reserves).
- `ramoops@48090000`: size `0xe0000`, record `0x1000`, console `0x40000`,
  pmsg `0x40000`.
- `ssmr-reserved-cma_memory`: dynamic shared DMA pool, reusable, live size
  `0x26000000` (608 MiB), alignment `0x1000000`.
- `framebuffer@fe41a000`: size `0x1bdd000`; `no-map` is removed only while the
  temporary framebuffer debug patch is active.
- `tkv-reserved@ffff7000`, `tran_devmsg@7ffaf000`, `tee@70000000` (96 MiB),
  `tee_sec@7de00000`, `gz@7ec00000` (18 MiB), `gz_log@7e600000`,
  `unmap@7e800000`, `mcupm@7fea0000`, modem/SSPM/SCP/CCCI/AP-MD/md_mem/consys/
  crypto/BL31/AEE entries: copied from the live T1101 map.
- `dramc_rk0@13ffff000`, `dramc_rk1@23ffff000`: 8 GiB rank boundaries.
- Some live regions overlap (e.g. dfdmcu/framebuffer); memblock merges them.

## Early/SoC nodes

- CPUs: 6× A55 (`reg` 0, 0x100..0x500) + 2× A76 (0x600, 0x700),
  `enable-method = "psci"`; PSCI `arm,psci-1.0`, `smc`.
- GICv3 at `0x0c000000`/`0x0c040000`, 4 interrupt cells, PPI partitions for
  cluster0/cluster1.
- Arch timer PPIs are level-high (matches live DT).
- UFS: `ufs@11270000`, PHY disabled, `phys` removed, `vcc-supply =
  &mt6366_vemc_reg`, T1101 UFS clocks, `mediatek,ufs-disable-mcq` /
  `broken-vcc`.
- USB: `usb2@11200000` peripheral/high-speed + `u2phy`, TPHY at `11f40000`.
- Core enabled: UART0, pwrap/MT6366 regulators/RTC/ADC, clocks, pinctrl,
  watchdog, ramoops/pstore, ext4, UFS, MUSB, configfs, RT1711 TCPC.
- Disabled for milestone 1: DSI/panel/display pipeline, SPI0 touch, audio/AFE,
  itel FS2105 amp, SGM41542 charger, AW8622 haptic, PN544 NFC, keypad, MMC1,
  CONNSYS/Wi-Fi.
- Live panel is `nt36672e_fhdp...`; touch resolution 1200×1920. The itel
  FT8057S node is a placeholder only.

## TODOs

Confirm every reserved address after first mainline boot; port panel/touch/
audio/charger/gauge; only then enable those nodes. The DTB is embedded, so
every DTS edit requires the normal `image`/`boot` rebuild.
