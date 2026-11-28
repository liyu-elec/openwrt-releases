#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
APK_BIN=${APK_BIN:-$(command -v apk || true)}
ARCH=${1:-aarch64_cortex-a53}

if [[ -z "$APK_BIN" || ! -x "$APK_BIN" ]]; then
	printf 'Set APK_BIN to an apk-tools 3.x host binary, for example:\n' >&2
	printf '  APK_BIN=/path/to/openwrt/staging_dir/host/bin/apk %s %s\n' "$0" "$ARCH" >&2
	exit 1
fi

if [[ ! "$("$APK_BIN" --version)" =~ ^apk-tools\ 3\. ]]; then
	printf 'apk-tools 3.x is required for OpenWrt ADB indexes.\n' >&2
	exit 1
fi

ARCH_DIR="$ROOT/artifacts/$ARCH"
if [[ ! -d "$ARCH_DIR" ]]; then
	printf 'Architecture directory does not exist: %s\n' "$ARCH_DIR" >&2
	exit 1
fi

updated=0
while IFS= read -r -d '' feed_dir; do
	mapfile -d '' apks < <(find "$feed_dir" -maxdepth 1 -type f -name '*.apk' -print0)
	if (( ${#apks[@]} == 0 )); then
		continue
	fi

	# Indexing only reads package metadata. This does not make device-side
	# signature verification less strict.
	(
		cd "$feed_dir"
		"$APK_BIN" --allow-untrusted mkndx --output packages.adb ./*.apk
		if [[ -f index.json ]]; then
			sha256sum ./*.apk packages.adb index.json > sha256sums
		else
			sha256sum ./*.apk packages.adb > sha256sums
		fi
	)
	printf 'Reindexed %s (%s APK files)\n' "${feed_dir#"$ROOT"/}" "${#apks[@]}"
	updated=$((updated + 1))
done < <(find "$ARCH_DIR" -mindepth 1 -maxdepth 1 -type d -print0 | sort -z)

if (( updated == 0 )); then
	printf 'No feeds with APK files were found under %s.\n' "$ARCH_DIR" >&2
	exit 1
fi
