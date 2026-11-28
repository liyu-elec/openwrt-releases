# OpenWrt 成品仓库变更通知

日期：2026-11-28

成品仓库：`liyu-elec/openwrt-releases`

公开地址：<https://openwrt-releases.leop.eu.org/>

本文可直接转发给 `liyu-elec/openwrt` 仓库维护者。

## 一、仓库定位

`openwrt-releases` 现在是一个**纯制成品仓库**：

- 不保存 OpenWrt 源码、私有 App 源码、构建配置或签名私钥。
- OpenWrt 构建 Actions 负责生成 APK、`packages.adb`、`index.json` 和 `sha256sums`。
- Actions 将当前构建结果推送到本仓库的 `main` 分支。
- Cloudflare Workers Builds 监听 `main`，自动构建并部署静态 APK feed。
- GitHub Releases 继续作为历史构建和 ROM 的归档入口，但不再是 APK 的唯一下载来源。

## 二、当前目录约定

```text
artifacts/
  aarch64_cortex-a53/
    base/
      *.apk
      packages.adb
      index.json
      sha256sums
    packages/
    luci/
    private/          # 私有 App 开始发布后创建
```

约定如下：

1. APK 文件名必须严格为 `包名-版本.apk`，例如：

   ```text
   private-demo-1.0.0-r1.apk
   ```

2. `packages.adb` 必须与同目录的 APK 对应。
3. Actions 发布时应**全量替换对应 feed 目录**，不要叠加旧版本。
4. `base`、`packages`、`luci` 必须发布；`private` 存在时才发布。
5. ROM 继续通过 GitHub Releases 发布，不放入 `artifacts/`。

## 三、自动发布链路

目标链路：

```text
OpenWrt 构建完成
  → 生成 dist/apk/<feed>/
  → 创建/更新 GitHub Release
  → 克隆 openwrt-releases
  → 替换 artifacts/aarch64_cortex-a53/<feed>/
  → 提交并推送 main
  → Cloudflare Workers Builds 自动部署
```

建议 Actions 提交信息：

```text
artifacts: OpenWrt APK <short-sha>
```

## 四、OpenWrt 仓库需要配合的变更

本仓库已经提供验证过的补丁：

```text
docs/openwrt-auto-publish.patch
```

在干净的 OpenWrt 源码仓库应用：

```sh
git apply /path/to/openwrt-releases/docs/openwrt-auto-publish.patch
sh -n scripts/ci/publish-release.sh
git add scripts/ci/publish-release.sh
git commit -m "ci: publish APK feed to Cloudflare Workers repository"
```

补丁保留原有 GitHub Release 发布逻辑，并增加：

- 克隆 `openwrt-releases/main`；
- 全量同步 `base`、`packages`、`luci`；
- 如果存在 `dist/apk/private/`，同步 `private`；
- 使用 `github-actions[bot]` 身份提交；
- 推送 `main`，触发 Workers Builds；
- push 冲突时自动 rebase 后重试。

`RELEASE_TOKEN` 需要对 `liyu-elec/openwrt-releases` 有 **Contents: Read and write** 权限。

## 五、Cloudflare Workers Builds 配置

| 项目 | 值 |
| --- | --- |
| Worker 名称 | `openwrt-releases` |
| Git 分支 | `main` |
| 构建命令 | `npm run build` |
| 部署命令 | `npx wrangler deploy` |
| 预览命令 | `npx wrangler preview` |
| Access 保护 | 关闭 |
| 自定义域名 | `openwrt-releases.leop.eu.org` |

静态资源输出目录由 `wrangler.toml` 指定：

```toml
[assets]
directory = "./dist"
```

仓库默认构建域名已经是：

```text
https://openwrt-releases.leop.eu.org/
```

只有切换域名时才需要设置 `SITE_URL` 覆盖。

## 六、设备仓库地址

当前架构：`aarch64_cortex-a53`

```text
https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/base/packages.adb
https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/packages/packages.adb
https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/luci/packages.adb
/aarch64_cortex-a53/targets/packages.adb
```

私有 App 发布后增加：

```text
https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/private/packages.adb
```

设备配置示例：

```sh
cat > /etc/apk/repositories.d/liyu-elec.list <<'EOF'
https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/base/packages.adb
https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/packages/packages.adb
https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/luci/packages.adb
/aarch64_cortex-a53/targets/packages.adb
EOF

apk update
apk add <package-name>
```

只有 `private/packages.adb` 实际存在时才添加私有 feed。

## 七、限制与注意事项

- Cloudflare Workers Static Assets 单文件上限为 **25 MiB**。构建脚本会主动拒绝超限 APK。
- 超过 25 MiB 的 APK 需要迁移到 R2，并通过 Worker 流式分发。
- Workers Static Assets 默认不返回 `206 Range` 响应；普通 `apk` 下载不受影响，需要断点续载时再增加 Worker 处理。
- 不要关闭 APK 签名校验，不要在设备上使用 `--allow-untrusted` 安装软件包。
- 当前公开分发模型适合“源码私有、加密后的 APK 公开”。如果加密后的 APK 也必须私有，需要额外设计鉴权。

## 八、已完成的验证

- 现有 Release 的 88 个 APK 已迁移到 `artifacts/`。
- `base`、`packages`、`luci` 的 APK 数量与 `packages.adb` 索引数量一致。
- 所有 `sha256sums` 校验通过。
- 本地通过真实 HTTP 服务完成 `apk update` 和 `apk fetch`。
- `npm ci` 通过。
- `wrangler deploy --dry-run` 通过。

维护者应用 Action 补丁并推送 OpenWrt 提交后，下一次 `apk` 或 `both` 构建即可全自动更新成品仓库和 Cloudflare Worker。
