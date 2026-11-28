# OpenWrt Releases

Public binary artifacts for the customized OpenWrt build.

- APK packages and `packages.adb` indexes are stored under `artifacts/`.
- Cloudflare Workers Builds generates and deploys the static feed from `dist/`.
- ROM images and checksums remain attached to GitHub Releases.
- No source code, private build configuration, signing keys, credentials, or device identity data is stored here.

## APK feed

Cloudflare Workers Builds setup, device instructions, and the OpenWrt Actions auto-publish patch are in [docs/cloudflare-workers.md](docs/cloudflare-workers.md). A maintainer-ready change notice is in [docs/maintainer-notice.md](docs/maintainer-notice.md).

Worker name:

```text
openwrt-releases
```

Repository URL:

```text
https://openwrt-releases.leop.eu.org/
```

The build defaults to this domain; set `SITE_URL` only when overriding it. Current architecture:

```text
aarch64_cortex-a53
```

Available feeds:

```text
/aarch64_cortex-a53/base/packages.adb
/aarch64_cortex-a53/packages/packages.adb
/aarch64_cortex-a53/luci/packages.adb
/aarch64_cortex-a53/targets/packages.adb
```

A separate `private` feed is added when the first private application is published.

## Publish an update

Import an existing GitHub Release:

```sh
APK_BIN=/path/to/openwrt/staging_dir/host/bin/apk \
  ./scripts/import-github-release.sh <release-tag> <feed> aarch64_cortex-a53
```

Or copy newly built APKs into `artifacts/aarch64_cortex-a53/<feed>/`, reindex, and push:

```sh
APK_BIN=/path/to/openwrt/staging_dir/host/bin/apk \
  ./scripts/reindex.sh aarch64_cortex-a53
npm run build
git push origin main
```

Cloudflare Workers Static Assets rejects APKs larger than 25 MiB. See the deployment guide for the R2 migration path.

## ROM

Download the desired `sysupgrade.itb` from the Releases page and verify its checksum before flashing.

## Security

Only install artifacts from official releases. Do not disable package signature verification or use `--allow-untrusted` unless you independently verify the package.
