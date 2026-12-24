# Omarchy on T1101

The desktop is the official aarch64 Omarchy package set installed onto Arch Linux ARM. No Omarchy ISO, Limine bootloader, or replacement kernel is used; Android's boot chain and the stock GKI/vendor-module stack remain responsible for boot and device hardware.

## Rootfs workflow behavior

`.github/workflows/rootfs.yml` installs the current stable `omarchy` and `omarchy-settings` packages from the Omarchy repository, applies the upstream aarch64 default package composition, and records the resolved package list. The two current package-name changes are handled explicitly (`nvim` maps to `neovim`; `dotnet-runtime` maps to `dotnet-runtime-bin`). The workflow refuses to produce an image if the expected package set is incomplete or the Omarchy packages are missing.

The T1101 image does not blindly run `omarchy-apply-system`: that upstream installer runs many laptop/UEFI/vendor-specific setup steps unrelated to this Android GKI device. Instead, the image configures only the required services and user state: greetd/UWSM session, NetworkManager/systemd-resolved, USB gadget, SSH host keys, T1101 hardware bring-up, and the ext4 growth service.

## Account and access notes

- Desktop user is `hypr` (UID 1001), seeded from Omarchy's packaged `/etc/skel` and finalized with `omarchy-provision-user --first-install` in its image-build context.
- Fresh images set the password for both `root` (SSH) and `hypr` (desktop/sudo) to `admin`. Change both after first login before enabling the lock screen or exposing the tablet to another network. `alarm` is locked.
- Autologin is enabled for initial setup. Idle lock and screensaver are disabled by default until the owner opts in.
- No SSH key is baked in; root password SSH is enabled by default. SSH server host keys and the pacman master keyring are generated uniquely on first boot, and the SSH helper uses trust-on-first-use rather than a shared host key.

See `README.md` and `docs/WORKING-STATE.md` for the current hardware status.
