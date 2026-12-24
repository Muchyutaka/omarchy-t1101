# Device access tools (T1101)

These host-side tools target the T1101 USB CDC-NCM/ECM debug gadget. They are for use only after a validated Linux image boots; no device is currently connected or tested in this work session.

| File | Purpose |
|---|---|
| `tablet` | SSH to the tablet as root over USB (or a user-supplied network address). |
| `ssh-config.snippet` | Optional `~/.ssh/config` entry for `ssh omarchy-tablet`. |
| `host-usbnet.sh` | Find the fixed-MAC USB ethernet interface and configure host address `172.16.42.2/24`. |
| `host/05-omarchy-tablet.network` | Optional persistent host config for systemd-networkd. |
| `tsh` / `tsh-put` | Run commands or transfer files through the initramfs telnet rescue shell. `tsh-put` requires `socat`. |
| `usb-proxy.py` | Optional HTTP/HTTPS proxy on the host USB interface. |
| `device-frame.sh` | Frame a screenshot for documentation (ImageMagick 7 required). |

## USB link

The initramfs configures the tablet side as `172.16.42.1/24`; the host helper configures `172.16.42.2/24`. Fixed MACs are NCM tablet `02:a1:b2:c3:d4:01` / host `02:a1:b2:c3:d4:02`, or ECM tablet `02:a1:b2:c3:d4:11` / host `02:a1:b2:c3:d4:12`.

```sh
tools/host-usbnet.sh --wait
ping 172.16.42.1
```

Early initramfs rescue uses unauthenticated telnet on port 23 (or fallback netcat on 2323) and is reachable only over the directly attached USB link. The installed rootfs is intended to use key-only SSH and generate unique server host keys on first boot. `tools/tablet` uses OpenSSH `accept-new` on first contact, then checks the recorded host key on later connections.

## SSH key handling

The rootfs image authorizes one public key for root. The matching private key is local-only and must never be committed or uploaded as a public workflow artifact. The current build key is kept under ignored `../work/keys/`; `tools/tablet` and `rootfs/deploy-onboard.sh` use it by default if present. Keep a separate backup. No root SSH key is stored in the repository. Set `OMARCHY_TABLET_SSH_KEY` to your own ed25519 `.pub` file (or `OMARCHY_TABLET_SSH_PUBKEY` to the key text) when building, and set `TABLET_SSH_KEY` to the matching private key when connecting.

The `hypr` desktop account has no password baked in and initially autologins; its idle lock/saver are disabled. Sudo requires a password and is intentionally unavailable until the owner sets one over the private USB SSH link. Set a password before enabling the lock screen or exposing the tablet to another network.

## Rescue utilities

```sh
tools/tsh 'cat /run/initramfs.log'
tools/tsh-put stage1.cpio /tmp/stage1.cpio 0644
```

Do not use these tools to write partitions. Partition backup and flashing safety rules are in [`../docs/T1101-SAFETY.md`](../docs/T1101-SAFETY.md).
