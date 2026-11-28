# OpenWrt Releases

Public binary artifacts for the customized OpenWrt build.

- APK packages and `packages.adb` indexes are stored under `artifacts/`.
- Cloudflare Pages builds the static site from `site/` and `artifacts/`.
- ROM images and checksums remain attached to GitHub Releases.
- No source code, private build configuration, signing keys, credentials, or device identity data is stored here.

## APK feed

Cloudflare Pages setup, device instructions, and the OpenWrt Actions auto-publish patch are in [docs/cloudflare-pages.md](docs/cloudflare-pages.md).

Default Pages URL:

```text
https://openwrt-apk.pages.dev
```

Current architecture:

```text
aarch64_cortex-a53
```

Available feeds:

```text
/aarch64_cortex-a53/base/packages.adb
/aarch64_cortex-a53/packages/packages.adb
/aarch64_cortex-a53/luci/packages.adb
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
./scripts/build-site.sh
git push origin main
```

Cloudflare Pages rejects APKs larger than 25 MiB. See the deployment guide for the R2 migration path.

## ROM

Download the desired `sysupgrade.itb` from the Releases page and verify its checksum before flashing.

## Security

Only install artifacts from official releases. Do not disable package signature verification or use `--allow-untrusted` unless you independently verify the package.
