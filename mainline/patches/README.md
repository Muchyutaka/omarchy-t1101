# Patch series

The Q25 reference series is imported under `../reference/q25/patches/` for
study. Start with the generic MT6789 SoC patches (`0001-0022`) and carry only
the generic 7.3 fixes that apply to the T1101.

Keep Q25 board patches and Q25 drivers out of the active T1101 series unless
they are hardware-agnostic. The T1101 board layer and its drivers belong here,
not in a copy of the Q25 tree.

The expected order is:

1. MT6789 SoC support (clocks, pinctrl, IOMMU, SMI, PMIC, cpufreq, Panfrost).
2. T1101 DTS + board fixups.
3. T1101 panel/touch/audio/power drivers.
4. CONNSYS Wi-Fi/BT and USB role switching.

Every patch must retain its SPDX/GPL headers and upstream attribution.
