#!/bin/sh
# Check out the public mainline reference trees for local study.
# The trees are gitignored; no reference code is committed to this branch.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
refs="$here/refs"
mkdir -p "$refs"

clone() {
  url=$1
  dir=$2
  if [ -d "$refs/$dir/.git" ]; then
    git -C "$refs/$dir" fetch --depth=1 origin
    git -C "$refs/$dir" reset --hard FETCH_HEAD
  else
    git clone --depth=1 "$url" "$refs/$dir"
  fi
}

clone https://github.com/hanxthvy/itel-rs4-linux.git itel-rs4-linux
clone https://github.com/wolf109909/zinwa-q25-linux.git zinwa-q25-linux
clone https://github.com/sysretq0/advan-x1-android-mainline.git advan-x1-android-mainline
clone https://gitlab.nura.eco/ellyq/mtk_g99-mainline.git mtk_g99-mainline

printf 'Reference trees in %s\n' "$refs"
