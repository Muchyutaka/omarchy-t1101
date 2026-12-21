# Omarchy 4.6.1 on T1101

The planned desktop is the official aarch64 Omarchy 4.6.1 package set installed onto Arch Linux ARM. No Omarchy ISO, Limine bootloader, or replacement kernel is used; Android's boot chain and the stock GKI/vendor-module stack remain responsible for boot and device hardware.

## Rootfs workflow behavior

`.github/workflows/rootfs.yml` installs the official `omarchy` and `omarchy-settings` packages pinned to `4.6.1-1`, applies the upstream aarch64 default package composition, and records the resolved package list. The two current package-name changes are handled explicitly (`nvim` maps to `neovim`; `dotnet-runtime` maps to `dotnet-runtime-bin`). The workflow refuses to produce an image if the expected package set or Omarchy versions are missing.

The T1101 image does not blindly run `omarchy-apply-system`: that upstream installer runs many laptop/UEFI/vendor-specific setup steps unrelated to this Android GKI device. Instead, the image configures only the required services and user state: greetd/UWSM session, NetworkManager/systemd-resolved, USB gadget, SSH host keys, T1101 hardware bring-up, and the ext4 growth service.

## Account and access notes

- Desktop user is `hypr` (UID 1001), seeded from Omarchy's packaged `/etc/skel` and finalized with `omarchy-provision-user --first-install` in its image-build context.
- It autologins for initial setup. No account password is baked into the image; idle lock/saver are disabled until the owner sets a password and opts in.
- The image contains a single public key for root SSH access over the USB gadget. The private key is generated locally and must remain private. SSH server host keys are generated uniquely on first boot; the helper uses trust-on-first-use rather than a shared host key.
- `hypr` is in the wheel group with passwordless sudo for initial single-user operation. This is a deliberate convenience/security trade-off; set a password and review sudo policy after first access.

These are build-time choices, not hardware-validated behavior. See `README.md` and `docs/T1101-SAFETY.md` for current status and boundaries.
