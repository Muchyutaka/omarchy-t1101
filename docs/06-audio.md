# Master audio implementation

Branch: `master` (vendor-kernel Omarchy). This is not the mainline audio port.

## Status

Audio works on the installed Omarchy system using the stock MT6366 codec and
vendor kernel modules. Speaker and internal microphone are the supported paths;
the exact current matrix is maintained in `docs/WORKING-STATE.md`.

## Stack

```text
vendor kernel (GKI 5.10.237)
  -> vendor audio modules loaded by initramfs/rootfs module lists
  -> MT6366 codec + MT6789 AFE
  -> ALSA/PulseAudio
  -> UCM profile for the T1101 speaker route
  -> desktop volume controls / test helpers
```

The Android vendor ramdisk supplies the kernel modules and firmware. Stage0
loads the vendor module closure; after `switch_root`, Omarchy/PulseAudio owns
routing and volume.

## Files

| Path | Purpose |
| --- | --- |
| `rootfs/onboard/load-audio.list` | Modules loaded for the audio path after rootfs boot. |
| `rootfs/onboard/load-modules.sh` | Generic ordered module loader used by onboard lists. |
| `rootfs/audio/51-tablet-speaker.conf` | PulseAudio/ALSA speaker configuration. |
| `rootfs/audio/tablet-speaker.conf` | Alternate/table speaker routing config. |
| `rootfs/audio/ucm2/MediaTek/mt6789-mt6366/HiFi.conf` | ALSA UCM HiFi profile for MT6789+MT6366. |
| `rootfs/audio/ucm2/MediaTek/mt6789-mt6366/mt6789-mt6366.conf` | UCM device description. |
| `rootfs/audio/install-ucm.sh` | Installs the UCM files into the rootfs. |
| `archive/iplay/audio/` | Historical audio experiments/diagnostics; not the current path. |

## Install/deploy

`rootfs/build-rootfs.sh` copies the rootfs overlays and runs the onboard
install steps. For an existing tree, use `rootfs/edit-rootfs.sh` and deploy the
UCM files with `rootfs/audio/install-ucm.sh` (inspect the script first; it is
rootfs-side).

## Debugging

- Check loaded modules with `lsmod`/`dmesg` on the tablet.
- Check `aplay -l`, `pactl list short sinks/sources`, and the selected UCM
  profile.
- The archive diagnostics (`archive/iplay/audio/diag/`) document historical
  jack/route/PCM probes and are not part of the supported path.
- Do not copy mainline audio nodes/DTS into master; the two branches use
  different kernels and bindings.

## Limitations

- Audio support depends on the vendor modules matching the rebuilt GKI kernel.
- There is no supported mainline codec/amp path yet; that belongs to the
  `mainline` branch and is currently disabled there.
