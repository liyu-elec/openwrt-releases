#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
REPO=${REPO:-liyu-elec/openwrt-releases}
APK_BIN=${APK_BIN:-$(command -v apk || true)}

usage() {
	printf 'Usage: %s <release-tag> <feed> [architecture]\n' "$0" >&2
	printf 'Example: APK_BIN=/path/to/openwrt/staging_dir/host/bin/apk %s apk-private-1.0.0 private aarch64_cortex-a53\n' "$0" >&2
	exit 1
}

[[ $# -ge 2 && $# -le 3 ]] || usage
TAG=$1
FEED=$2
ARCH=${3:-aarch64_cortex-a53}

[[ "$FEED" =~ ^[a-z0-9][a-z0-9._-]*$ ]] || {
	printf 'Invalid feed name: %s\n' "$FEED" >&2
	exit 1
}
[[ "$ARCH" =~ ^[a-z0-9][a-z0-9._-]*$ ]] || {
	printf 'Invalid architecture name: %s\n' "$ARCH" >&2
	exit 1
}

if ! command -v gh >/dev/null 2>&1; then
	printf 'Required executable is missing: gh\n' >&2
	exit 1
fi
if [[ -z "$APK_BIN" || ! -x "$APK_BIN" ]]; then
	printf 'Required executable is missing: %s\n' "${APK_BIN:-apk}" >&2
	exit 1
fi

TMP=$(mktemp -d "${TMPDIR:-/tmp}/openwrt-release.XXXXXX")
trap 'rm -rf -- "$TMP"' EXIT

gh release download "$TAG" --repo "$REPO" --dir "$TMP" \
	--pattern '*.apk' \
	--pattern 'packages.adb' \
	--pattern 'index.json'

mapfile -d '' downloaded < <(find "$TMP" -maxdepth 1 -type f -name '*.apk' -print0)
if (( ${#downloaded[@]} == 0 )); then
	printf 'Release %s contains no APK assets.\n' "$TAG" >&2
	exit 1
fi
if [[ ! -f "$TMP/packages.adb" ]]; then
	printf 'Release %s is missing packages.adb.\n' "$TAG" >&2
	exit 1
fi

DEST="$ROOT/artifacts/$ARCH/$FEED"
mkdir -p -- "$DEST"

for apk in "${downloaded[@]}"; do
	dump=$("$APK_BIN" adbdump "$apk")
	name=$(printf '%s\n' "$dump" | awk '$1 == "name:" { print $2; exit }')
	version=$(printf '%s\n' "$dump" | awk '$1 == "version:" { print $2; exit }')
	if [[ -z "$name" || -z "$version" ]]; then
		printf 'Cannot read package metadata from %s.\n' "${apk##*/}" >&2
		exit 1
	fi

	canonical="$DEST/$name-$version.apk"
	if [[ -e "$canonical" ]] && ! cmp -s -- "$apk" "$canonical"; then
		printf 'Refusing to overwrite different package: %s\n' "${canonical#"$ROOT"/}" >&2
		exit 1
	fi
	cp -- "$apk" "$canonical"
	printf 'Imported %s\n' "${canonical#"$ROOT"/}"
done

cp -- "$TMP/packages.adb" "$DEST/packages.adb"
if [[ -f "$TMP/index.json" ]]; then
	cp -- "$TMP/index.json" "$DEST/index.json"
fi

(
	cd "$DEST"
	sha256sum ./*.apk packages.adb > sha256sums
)

printf 'Release %s imported into artifacts/%s/%s.\n' "$TAG" "$ARCH" "$FEED"
printf 'Review the changes, then run scripts/build-site.sh before committing.\n'
