# Mainline debugging, QEMU and boot markers

## Current failure

Mainline via `fastboot boot` returns to the vendor `5.10.237-android12-9-00014`
Omarchy slot. No NCM/USB, no initramfs shell, no pstore/pmsg record. A vendor
kernel with a changed version string boots as `...90014`, proving fastboot boot
works. The failure is before postcore/ramoops; pstore is blind here.

## Test matrix summary

Failed tests (all fall back to vendor unless noted):

- initial image, initramfs mount-dir fix, live reserved-memory map, timer
  level-high, rescue initramfs+pmsg;
- `console=tty0` only and **no** console;
- `mem=7G`, `mem=6G`;
- `nosmp` with clock flags preserved;
- GPU/CMDQ/cpufreq-hw disabled by compatible-string patches;
- `nosmp` without clk/pd flags: white-screen hang (invalid test; not evidence).

Ruled out: image format, fastboot path, embedded-DTB handoff, initramfs code,
console args, memory size, SMP-only, those three driver probes.

## QEMU proof

QEMU (Docker, `qemu-system-aarch64`) with a minimal `virt` DTB, GICv3, PL011,
PSCI **hvc** (`-M virt,gic-version=3`) boots the same Image/DTB/initramfs to:

```text
Run /t1101-init as init process
t1101-m1: init alive, kernel 7.3.3-t1101, cmdline ...
```

This proves the kernel and initramfs are structurally valid. It does not prove
T1101 hardware. QEMU TCG does not implement SMC for PSCI; use `hvc` in the QEMU
DTB. Full setup is in `mainline/IMPLEMENTATION.md`.

## Framebuffer boot markers

Temporary patch `0002-t1101-fb-boot-markers.patch` writes rows at
`0xfe41a000`, stride 4800, width 1200:

| Row | Color | Stage |
| --- | --- | --- |
| 0 | red | `head.S` entry, before MMU |
| 64 | green | after `setup_arch` |
| 96 | blue | after `init_IRQ` |
| 128 | yellow | after `console_init` |
| 160 | magenta | after `smp_prepare_cpus` |
| 192 | cyan | after early initcalls |
| 224 | white | after `smp_init` |
| 256 | orange | before `do_basic_setup` |
| 288 | purple | after `do_basic_setup` |
| 320 | pink | after `wait_for_initramfs` |

If red appears, the framebuffer assumption is right and the highest visible
row localizes the hang. If no red appears, the framebuffer base/stride/panel
scanout assumption is wrong; the next fallback is a real UART/earlycon or a
simple-framebuffer/fbcon build.

## pstore / logs

- Expected runtime marker: `/proc/device-tree/chosen/void,dtb` = `t1101-m1`.
- Mainline logs to `/dev/kmsg` and `/dev/pmsg0`; vendor `/sys/fs/pstore` was
  empty after failures. `systemd-pstore` is disabled and
  `/var/lib/systemd/pstore` empty.
- On a white-screen hang, wait at least 60–90 s for the initramfs rescue
  gadget before power-cycling; the rootfs wait is 60 s.
- Do not use `fastboot flash` for debugging.

## Useful commands

```sh
# on the host, after a successful boot
/home/yutaka/t1101linux/omarchy-t1101/tools/host-usbnet.sh --wait
ssh root@172.16.42.1
uname -r
cat /proc/device-tree/chosen/void,dtb

# rescue path
nc 172.16.42.1 2323
```
