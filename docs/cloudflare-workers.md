# Cloudflare Workers Builds 配置与发布

本仓库是制成品仓库：OpenWrt 构建 Actions 负责生成并推送 APK/索引，Cloudflare Workers Builds 负责构建静态资源并自动部署。这里不保存私有源码、构建配置或签名私钥。

## 1. Workers Builds 项目设置

按截图中的 Workers Builds 界面填写：

| 项目 | 值 |
| --- | --- |
| 项目名称 | `openwrt-releases` |
| Git 分支 | `main` |
| 构建命令 | `npm run build` |
| 部署命令 | `npx wrangler deploy` |
| 预览命令 | `npx wrangler preview` |
| 启用预览构建 | 可保持开启 |
| 使用 Cloudflare Access 保护 | 关闭 |

不需要在界面中填写构建输出目录。`wrangler.toml` 已配置：

```toml
[assets]
directory = "./dist"
```

`npm run build` 会执行 `scripts/build-site.sh`，生成 `dist/`；随后 `wrangler deploy` 上传整个静态资源目录。仓库通过 `.node-version` 固定使用 Node.js 22，并锁定 Wrangler 4.169.0。

## 2. 域名与 SITE_URL

仓库默认域名已经设置为：

```text
https://openwrt-releases.leop.eu.org/
```

`scripts/build-site.sh` 默认使用该域名生成 `repositories.txt`，因此正常部署不需要额外填写 `SITE_URL`。

如果切换域名，在 **高级设置 → Build variables** 或 **Settings → Build → Build variables and secrets** 中添加覆盖值，不要带结尾 `/`：

```text
SITE_URL=https://new-domain.example.com
```

## 3. 自定义域名

1. 进入 Worker → **Settings → Domains & Routes**。
2. 选择 **Add custom domain**。
3. 输入 `openwrt-releases.leop.eu.org`。
4. 等待域名和证书状态正常。
5. 确认构建生成的 `repositories.txt` 使用 `https://openwrt-releases.leop.eu.org/`。

> 如果目标用户主要在中国大陆，Cloudflare 的海外节点并不能保证稳定的国内访问。使用中国大陆可稳定访问的自有域名，或后续接入国内 CDN/对象存储，仍然有必要。若使用国内节点服务，需按服务商要求完成备案。

## 4. 仓库结构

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
    private/          # 首个私有 App 发布后创建
site/
  index.html
  _headers
scripts/
  build-site.sh
  import-github-release.sh   # 仅用于首次迁移
  reindex.sh                 # 仅用于本地维护
docs/
  cloudflare-workers.md
  openwrt-auto-publish.patch
wrangler.toml
package.json
package-lock.json
```

`dist/` 和 `node_modules/` 是构建产物，不要提交到 Git。

## 5. OpenWrt Actions 发布约定

`liyu-elec/openwrt` 的构建 Action 是 APK 的唯一权威来源。发布流程为：

1. OpenWrt 构建脚本生成 `dist/apk/<feed>/`。
2. Action 克隆 `liyu-elec/openwrt-releases` 的 `main` 分支。
3. 对每个 feed 原子替换 `artifacts/aarch64_cortex-a53/<feed>/`，而不是叠加旧版本。
4. 提交并推送 `main`。
5. Workers Builds 检测到提交后自动执行构建和部署。

建议提交信息：

```text
artifacts: OpenWrt APK <short-sha>
```

GitHub Token 需要满足：

- 对 `liyu-elec/openwrt-releases` 有 **Contents: Read and write** 权限；
- Action 中配置 Git 提交身份，例如 `github-actions[bot]`；
- 如果同时继续发布 GitHub Release，可继续复用现有的 `RELEASE_TOKEN`。

不要手工维护 `artifacts/` 后长期覆盖 Action 输出。GitHub Releases 用于保留历史构建，`artifacts/` 只保存当前 feed。

仓库附带已经验证过的 Action 补丁：[docs/openwrt-auto-publish.patch](openwrt-auto-publish.patch)。在干净的 OpenWrt 源码仓库应用：

```sh
git apply /path/to/openwrt-releases/docs/openwrt-auto-publish.patch
sh -n scripts/ci/publish-release.sh
git add scripts/ci/publish-release.sh
git commit -m "ci: publish APK feed to Cloudflare Workers repository"
```

推送该提交后，下一次 `apk` 或 `both` 构建就会自动执行完整发布流程。

## 6. 首次迁移现有 Release

如果 Actions 尚未开始推送仓库，可执行一次性迁移。脚本会把 Release 中不规范的 APK 文件名恢复为 `包名-版本.apk`，确保与 `packages.adb` 中的包名和版本一致。

```sh
export APK_BIN=/path/to/openwrt/staging_dir/host/bin/apk

./scripts/import-github-release.sh apk-base-4ab304e base aarch64_cortex-a53
./scripts/import-github-release.sh apk-packages-4ab304e packages aarch64_cortex-a53
./scripts/import-github-release.sh apk-luci-4ab304e luci aarch64_cortex-a53
```

脚本需要本机安装 GitHub CLI，并且当前账号已登录 GitHub。迁移完成后，后续更新交给 OpenWrt Actions。

## 7. 发布私有 App

私有 App 同样由构建 Actions 推送，推荐使用独立的 `private` feed：

1. 在 OpenWrt 中构建并签名 APK。
2. 构建产物放入 `dist/apk/private/`，其中必须包含 APK 和匹配的 `packages.adb`。
3. Action 将整个目录同步到 `artifacts/aarch64_cortex-a53/private/`。
4. 推送 `main` 后 Workers Builds 自动部署。

本地调试时可用 OpenWrt 宿主机 `apk` 工具重新生成索引：

```sh
APK_BIN=/path/to/openwrt/staging_dir/host/bin/apk \
  ./scripts/reindex.sh aarch64_cortex-a53
SITE_URL=https://openwrt-releases.leop.eu.org npm run build
```

## 8. 设备使用

部署完成后，将自动生成的 `repositories.txt` 内容写入设备：

```sh
cat > /etc/apk/repositories.d/liyu-elec.list <<'EOF'
https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/base/packages.adb
https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/packages/packages.adb
https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/luci/packages.adb
/aarch64_cortex-a53/targets/packages.adb
https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/private/packages.adb
EOF

apk update
apk add private-demo
```

只有 `private/packages.adb` 实际存在时才添加私有 feed 那一行。

## 9. 限制与排错

### 25 MiB 限制

Workers Static Assets 单个文件上限同样为 **25 MiB**。`scripts/build-site.sh` 会在发现超限 APK 时主动失败，避免不完整的 feed 被部署。

超过 25 MiB 的 APK 应改为：

- APK 二进制存入 Cloudflare R2；
- 通过 Worker 的 R2 binding 按原 feed 路径流式返回；
- 正确处理 `HEAD`、`Range`、`ETag` 和缓存。

### Range 请求

Workers Static Assets 默认对 Range 请求返回完整文件和 `200 OK`，不是 `206`。普通 `apk` 下载不受影响；如果需要断点续载，再把 APK 路径路由到 Worker 处理 Range。

### `apk update` 找不到新版本

确认设备访问的是 Worker 最终域名，并检查缓存：

```sh
curl -I https://openwrt-releases.leop.eu.org/aarch64_cortex-a53/private/packages.adb
apk update --force-refresh
```

### APK 下载返回 404

检查 APK 文件名是否严格为 `包名-版本.apk`。GitHub Release Asset 名称中的 `~` 曾被替换为 `.` 时，会导致索引按版本拼出的文件名与资产名不一致，应使用导入脚本恢复规范文件名。

### Workers Builds 没有更新

检查 OpenWrt Action 是否确实向 `openwrt-releases` 的 `main` 分支推送了提交，而不只是创建了 GitHub Release。Workers Builds 只监听仓库提交，不会自动读取 Release Asset。

### 私有性说明

本 Worker 默认公开，适合“源码私有、加密后的 APK 公开分发”。如果连加密后的 APK 也不允许公开下载，需要额外增加 Cloudflare Access、签名 URL 或自定义鉴权。路由器长期执行 `apk update` 时，不建议直接开启 Access 登录保护。
