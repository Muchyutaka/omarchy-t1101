#!/usr/bin/env bash
# Build the T1101 Arch Linux ARM + Omarchy root tree and ext4/sparse images.
# Run as root on the x86_64 GitHub runner after connectivity binaries are built.
set -euo pipefail

HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
REPO=$(cd -- "$HERE/.." && pwd)
WORK=${ROOTFS_WORK_DIR:-$REPO/work/rootfs}
DL=${ROOTFS_DL_DIR:-$WORK/dl}
TREE=${ROOTFS_TREE_DIR:-$WORK/tree}
OUT=${ROOTFS_OUT_DIR:-$WORK/out}
ARCHIVE=$DL/ArchLinuxARM-2026.08-aarch64-rootfs.tar.gz
OMARCHY_KEY=$HERE/keys/omarchy.gpg
OMARCHY_FINGERPRINT=40DFB630FF42BCFFB047046CF0134EE680CAC571

[[ $EUID -eq 0 ]] || { echo "Run with sudo: sudo rootfs/build-rootfs.sh" >&2; exit 1; }
# Fail before downloading/extracting/installing anything if the builder has not
# supplied a valid root SSH public key (configure-rootfs.sh enforces it again).
SSH_KEY_FILE=${OMARCHY_TABLET_SSH_KEY:-}
SSH_PUBKEY=${OMARCHY_TABLET_SSH_PUBKEY:-}
if [[ -z $SSH_KEY_FILE && -z $SSH_PUBKEY ]]; then
  echo "Set OMARCHY_TABLET_SSH_KEY=<path to your ed25519 public key> or OMARCHY_TABLET_SSH_PUBKEY=<key text>" >&2
  exit 1
fi
if [[ -n $SSH_KEY_FILE ]]; then
  [[ -f $SSH_KEY_FILE ]] || { echo "SSH public key file not found: $SSH_KEY_FILE" >&2; exit 1; }
  SSH_PUBKEY=$(<"$SSH_KEY_FILE")
fi
SSH_KEY_LINE=$(printf '%s\n' "$SSH_PUBKEY" | sed -n '1p')
if [[ ! $SSH_KEY_LINE =~ ^ssh-ed25519[[:space:]]+[A-Za-z0-9+/=]+([[:space:]].*)?$ ]]; then
  echo "Expected an ssh-ed25519 public key (public key only, no private keys)" >&2
  exit 1
fi
for cmd in bsdtar chroot mount umount sha256sum mke2fs img2simg; do
  command -v "$cmd" >/dev/null || { echo "Missing build tool: $cmd" >&2; exit 1; }
done
[[ -x $REPO/connectivity/out/mtk-wmt-init && -x $REPO/connectivity/out/mtk-bt-bridge ]] || {
  echo "Build connectivity/out/mtk-wmt-init and mtk-bt-bridge first" >&2
  exit 1
}
[[ -s $OMARCHY_KEY ]] || { echo "Missing Omarchy signing key: $OMARCHY_KEY" >&2; exit 1; }
mkdir -p "$WORK" "$OUT"

if [[ ! -s $ARCHIVE ]]; then
  if [[ -s $REPO/ArchLinuxARM-2026.08-aarch64-rootfs.tar.gz ]]; then
    mkdir -p "$DL"
    install -m 0644 "$REPO/ArchLinuxARM-2026.08-aarch64-rootfs.tar.gz" "$ARCHIVE"
  else
    ROOTFS_DL_DIR=$DL "$HERE/fetch-alarm.sh"
  fi
fi
ROOTFS_DL_DIR=$DL "$HERE/fetch-alarm.sh"

if [[ -e $TREE ]]; then
  echo "Refusing to overwrite existing tree: $TREE" >&2
  echo "Move it aside yourself before starting a fresh image build." >&2
  exit 1
fi
mkdir -p "$TREE"
bsdtar --extract --preserve-permissions --numeric-owner --xattrs \
  --file "$ARCHIVE" --directory "$TREE"

# qemu-user-binfmt registers the static aarch64 interpreter in the kernel; a
# failed probe here is much clearer than a later opaque chroot exec format error.
probe=$(chroot "$TREE" /usr/bin/uname -m 2>&1) || {
  echo "Cannot execute aarch64 binaries in the target chroot. Enable qemu-aarch64 binfmt first: $probe" >&2
  exit 1
}
[[ $probe == aarch64 ]] || { echo "Expected aarch64 chroot, got: $probe" >&2; exit 1; }

mounted=()
pseudo_present() { # $1 = proc|sys|dev; detect host pseudo-fs by its contents
  case $1 in
    proc) [ -e $TREE/proc/self ] ;;
    sys)  [ -e $TREE/sys/bus ] ;;
    dev)  [ -c $TREE/dev/null ] ;;
  esac
}
unmount_tree() {
  local target=$1
  mountpoint -q "$target" || return 0
  umount -R "$target" 2>/dev/null || umount -R -l "$target" 2>/dev/null
}
cleanup_mounts() {
  local i target mounts=()
  # The self-bind at $TREE holds a second mount instance: proc/sys/dev mounted
  # below it remain visible through that path even after their own unmount.
  # Detach the self-bind FIRST, then the pseudo filesystems become unreachable.
  unmount_tree "$TREE" || true
  for ((i=${#mounted[@]}-1; i>=0; i--)); do
    target=${mounted[i]}
    [ "$target" = "$TREE" ] && continue
    unmount_tree "$target" || true
  done
  # Package/user helper scripts may leave extra bind mounts below the tree
  # (the Omarchy hardware-VM detector stub is one). Catch everything, not only
  # the four paths we mounted ourselves; mke2fs must never see host pseudo
  # filesystems such as /sys/.../bind while it populates the ext4 image.
  mapfile -t mounts < <(findmnt -rn -o TARGET -R "$TREE" 2>/dev/null | sort -r)
  for target in "${mounts[@]}"; do
    unmount_tree "$target" || true
  done
  # findmnt/mountpoint can report "clean" while a recursive bind is still
  # alive (umount -R races with disappearing submounts). Check the actual
  # contents of the pseudo directories instead and lazy-unmount until the
  # host filesystems are really gone.
  local p i
  for p in proc sys dev; do
    for ((i = 0; i < 6; i++)); do
      pseudo_present "$p" || break
      umount -R -l "$TREE/$p" 2>/dev/null || umount -l "$TREE/$p" 2>/dev/null || true
      sleep 0.2
    done
    if pseudo_present "$p"; then
      echo "Could not unmount host $p from $TREE" >&2
      return 1
    fi
  done
  local leftover
  leftover=$(findmnt -rn -o TARGET -R "$TREE" 2>/dev/null || true)
  if [[ -n $leftover ]]; then
    echo "Could not unmount all host mounts below $TREE:" >&2
    printf '%s\n' "$leftover" >&2
    return 1
  fi
}
trap 'cleanup_mounts || true' EXIT
# pacman CheckSpace inside a chroot needs / to appear as a mount in
# /proc/self/mounts. arch-chroot creates this self-bind automatically; mirror it
# explicitly because this workflow uses chroot directly for QEMU binfmt.
mount --bind "$TREE" "$TREE"
mounted+=("$TREE")
for name in proc sys dev; do
  dest=$TREE/$name
  mkdir -p "$dest"
  if ! mountpoint -q "$dest"; then
    case $name in
      proc) mount -t proc proc "$dest" ;;
      sys) mount --rbind /sys "$dest"; mount --make-rslave "$dest" ;;
      dev) mount --rbind /dev "$dest"; mount --make-rslave "$dest" ;;
    esac
    mounted+=("$dest")
  fi
done

# Pacman's Omarchy settings scriptlet checks these tmpfs paths during the
# image install. The real system gets /run from systemd after boot; seed its
# expected root-owned directory shape in the offline target for package hooks.
install -d -o 0 -g 0 -m 0755 "$TREE/run/lock"

# ALARM's initial resolv.conf points into its own systemd-resolved runtime,
# which does not exist in this build chroot. Restore the stub symlink after sync.
rm -f "$TREE/etc/resolv.conf"
install -m 0644 /etc/resolv.conf "$TREE/etc/resolv.conf"

cat >"$TREE/etc/pacman.conf" <<'EOF'
[options]
Architecture = aarch64
CheckSpace
Color
ParallelDownloads = 5
DownloadUser = alpm
DisableSandbox
IgnorePkg = linux-aarch64 upower
SigLevel = Required DatabaseOptional
LocalFileSigLevel = Optional

[omarchy]
Server = https://pkgs.omarchy.org/stable/$arch

[core]
Server = https://arm-stable-mirror.omarchy.org/$arch/$repo

[extra]
Server = https://arm-stable-mirror.omarchy.org/$arch/$repo

[alarm]
Server = https://arm-stable-mirror.omarchy.org/$arch/$repo
EOF

# Bootstrap official ALARM trust from the tarball and add the pinned Omarchy
# repository key explicitly. All package signatures remain required.
chroot "$TREE" /usr/bin/pacman-key --init
chroot "$TREE" /usr/bin/pacman-key --populate archlinuxarm
install -m 0644 "$OMARCHY_KEY" "$TREE/root/omarchy.gpg"
chroot "$TREE" /usr/bin/pacman-key --add /root/omarchy.gpg
chroot "$TREE" /usr/bin/pacman-key --lsign-key "$OMARCHY_FINGERPRINT"
chroot "$TREE" /usr/bin/pacman -Sy --noconfirm archlinuxarm-keyring omarchy-keyring
chroot "$TREE" /usr/bin/pacman-key --populate archlinuxarm omarchy

# The ALARM tarball ships the generic linux-aarch64 kernel (and its initramfs)
# plus ex-vi-compat. T1101 boots the rebuilt stock GKI image from boot_a, so the
# ALARM kernel is unused and would run Omarchy's btrfs initramfs hooks.
# ex-vi-compat also conflicts with Omarchy's vi package, which unattended
# pacman cannot resolve with a removal prompt. Remove both before any package
# transactions so resolving the Omarchy desktop set is deterministic.
chroot "$TREE" /usr/bin/pacman -R --noconfirm linux-aarch64 ex-vi-compat
rm -f "$TREE"/etc/mkinitcpio.d/linux-aarch64.preset* \
  "$TREE"/boot/initramfs-linux.img "$TREE"/boot/initramfs-linux-fallback.img
if chroot "$TREE" /usr/bin/pacman -Q linux-aarch64 ex-vi-compat >/dev/null 2>&1; then
  echo "Failed to remove stock ALARM linux-aarch64 or ex-vi-compat" >&2
  exit 1
fi

chroot "$TREE" /usr/bin/pacman -Syu --noconfirm --ignore linux-aarch64

# Pin the desktop runtime to the requested Omarchy release. Its pkg defaults
# manifest is applied just below, with the two current repository-name aliases
# resolved explicitly (nvim -> neovim, dotnet-runtime -> dotnet-runtime-bin).
# A dependency in this transaction needs the virtual ttf-font; pacman's
# non-interactive default provider is the full Maple Mono CN font, which
# conflicts with the basic variant in the defaults manifest. Request the basic
# provider up front so the dependency resolves to it and no interactive prompt
# is needed.
chroot "$TREE" /usr/bin/pacman -S --needed --noconfirm \
  maplemono-nf-cn-basic omarchy=4.6.1-1 omarchy-settings=4.6.1-1 openssh wpa_supplicant iw

mapfile -t defaults < <(chroot "$TREE" /usr/bin/env OMARCHY_PATH=/usr/share/omarchy \
  /usr/bin/omarchy-pkg-defaults aarch64)
packages=()
declare -A seen=()
for package in "${defaults[@]}"; do
  [[ -n $package ]] || continue
  case $package in
    nvim) package=neovim ;;
    dotnet-runtime) package=dotnet-runtime-bin ;;
  esac
  [[ -n ${seen[$package]+x} ]] && continue
  seen[$package]=1
  packages+=("$package")
done
((${#packages[@]} >= 150)) || {
  echo "Unexpectedly small Omarchy aarch64 package set (${#packages[@]} entries); refusing partial rootfs" >&2
  exit 1
}
printf '%s\n' "${packages[@]}" >"$WORK/omarchy-packages.txt"
# Pick the Qt multimedia backend explicitly so unattended pacman does not wait
# on a virtual-provider question (ffmpeg is also pacman's default choice).
chroot "$TREE" /usr/bin/pacman -S --needed --noconfirm qt6-multimedia-ffmpeg squeekboard "${packages[@]}"

# Validate exact Omarchy runtime versions and verify the resulting local DB has
# each package in the resolved architecture manifest.
chroot "$TREE" /usr/bin/pacman -Q omarchy omarchy-settings | tee "$WORK/omarchy-versions.txt"
grep -Fxq 'omarchy 4.6.1-1' "$WORK/omarchy-versions.txt"
grep -Fxq 'omarchy-settings 4.6.1-1' "$WORK/omarchy-versions.txt"
chroot "$TREE" /usr/bin/pacman -Q >"$WORK/installed-packages.txt"
while IFS= read -r package; do
  grep -q "^${package} " "$WORK/installed-packages.txt" || {
    echo "Expected Omarchy package was not installed: $package" >&2
    exit 1
  }
done <"$WORK/omarchy-packages.txt"

# Remove pacman package payloads from the image but retain repository databases
# so later online updates can begin with a coherent sync state.
rm -f "$TREE/var/cache/pacman/pkg"/*
rm -f "$TREE/root/omarchy.gpg"

# The root package list is useful in the build artifact for audit/reproduction.
install -d -m 0755 "$TREE/var/lib/omarchy-tablet"
install -m 0644 "$WORK/omarchy-packages.txt" "$TREE/var/lib/omarchy-tablet/omarchy-packages.txt"

# Omarchy user provisioning must see an aarch64 image build, not the host VM;
# its own platform-specific user setup is intentionally deferred to first run.
install -d -m 0755 "$TREE/var/lib/omarchy/image"
printf 'format=1\nplatform=aarch64\n' >"$TREE/var/lib/omarchy/image/target"
chmod 0644 "$TREE/var/lib/omarchy/image/target"
"$HERE/configure-rootfs.sh" "$TREE" "$REPO"

# Do not ship the builder's pacman master key. Omarchy's own first-boot
# provisioner will create a unique trusted keyring on the tablet.
rm -rf "$TREE/etc/pacman.d/gnupg"
install -m 0644 /dev/null "$TREE/var/lib/omarchy/image/pacman-keyring"
[[ ! -e $TREE/etc/pacman.d/gnupg && -f $TREE/var/lib/omarchy/image/pacman-keyring ]] || {
  echo "Image must have no shared pacman master key and must request first-boot keyring setup" >&2
  exit 1
}

# Do not let mke2fs traverse host-mounted /proc, /sys or /dev trees.
cleanup_mounts
mounted=()
trap - EXIT

# Make the checked-in setup helpers safe for anyone to run directly too.
"$HERE/make-rootfs-image.sh"

echo "Rootfs build complete: $OUT"
ls -lh "$OUT"
