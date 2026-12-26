# Kernel config

The Q25 reference uses:

- `refs/zinwa-q25-linux/cachyos/config-mt6789-mainline-7.3.aarch64`
- `refs/zinwa-q25-linux/docs/kernel.md`
- `refs/itel-rs4-linux/notes/overview.md`

Start from the Q25 config, then adapt for the T1101:

- mediatek-drm + DSI + T1101 panel
- Goodix touch
- MT6366 audio + Awinic amplifier drivers
- SC8989x charger + MT6358/MT6366 gauge
- MUSB/Type-C role switching
- MT6631 CONNSYS modules
- Panfrost and the T1101 GPU/IOMMU/clock nodes

Keep `CONFIG_MODVERSIONS` off, matching the reference requirement to install
the kernel with its complete module tree.
