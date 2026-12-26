# Imported reference material

This directory contains GPL-2.0 kernel patches and configs copied from the
Zinwa Q25 mainline tree for local study:

- Upstream: <https://github.com/wolf109909/zinwa-q25-linux>
- Imported commit: `ce9e3a4499b47393da6cb59ee96505d52fe92610`
- Files:
  - `q25/patches/mt6789-soc/` — MT6789 SoC support and Q25 board patches
  - `q25/patches/cachyos-7.3/` — BORE scheduler patch
  - `q25/config/config-mt6789-mainline-7.3.aarch64` — reference config
  - `q25/README.md`, `q25/kernel.md`, `q25/building.md` — original notes

The Q25 board patches are **reference material**, not T1101 board support.
Do not apply the Q25 board DTS or Q25 board drivers unchanged. Keep the
GPL-2.0/SPDX headers and upstream attribution when adapting them.

The itel RS4 reference is not copied here; check it out with
`mainline/scripts/fetch-references.sh` and use its panel/touch/audio notes.
