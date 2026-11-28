# OpenWrt Releases

This repository publishes binary OpenWrt artifacts only.

- ROM images and checksums are attached to GitHub Releases.
- APK packages and feed indexes may be attached to versioned Releases.
- Cloudflare Pages may provide a CDN mirror of the same artifacts.

No source code, private build configuration, signing keys, credentials, or device identity data is stored here.

## ROM

Download the desired `sysupgrade.itb` from the Releases page and verify its checksum before flashing.

## APK

Use the repository URL from the corresponding APK Release or CDN mirror:

```sh
apk update
apk add <package-name>
```

Exact repository URLs are device- and version-specific. Refer to the release notes for the matching feed.

## Security

Only install artifacts from official releases. Do not disable package signature verification or use `--allow-untrusted` unless you independently verify the package.
