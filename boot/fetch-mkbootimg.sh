#!/bin/bash
# Fetch AOSP mkbootimg/unpack_bootimg at the commit pinned by the GKI build manifest
# (tools/mkbootimg 34bc8bfb) into <repo>/work/mkbootimg. Third-party (Apache-2.0),
# not shipped in this repo. Each file is fetched from gitiles, checked against its
# exact sha256 below, and only then written; any mismatch aborts.
set -euo pipefail
REPO=$(cd "$(dirname "$0")/.." && pwd)
W=$REPO/work/mkbootimg
REV=34bc8bfb493401f7aadbd3b434f9fbfa521e9301
BASE="https://android.googlesource.com/platform/system/tools/mkbootimg/+/$REV"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$W"

fetch_verified() {
	local name=$1 expected=$2 actual
	curl -fsSL -o "$TMP/$name.b64" "$BASE/$name?format=TEXT"
	base64 -d "$TMP/$name.b64" >"$TMP/$name"
	actual=$(sha256sum "$TMP/$name" | awk '{print $1}')
	if [[ $actual != "$expected" ]]; then
		echo "ERROR: $name sha256 $actual != expected $expected at $REV" >&2
		exit 1
	fi
	install -m 0644 "$TMP/$name" "$W/$name"
	echo "$name: sha256 OK"
}

fetch_verified mkbootimg.py 2a8d05d34110f66c463668f43fc812ce2e46e66459c347eaadb080271df69aa8
fetch_verified unpack_bootimg.py 4497241a77ed7e64bc619282a91689a17f655a76419c988f42dd4f8fb4e2a72f
ls "$W"/mkbootimg.py "$W"/unpack_bootimg.py
