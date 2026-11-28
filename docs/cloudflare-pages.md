# Cloudflare Pages 配置与发布

本仓库是制成品仓库：OpenWrt 构建 Actions 负责生成并推送 APK/索引，Cloudflare Pages 负责构建静态站点和分发。这里不保存私有源码、构建配置或签名私钥。

## 1. Pages 项目设置

在 Cloudflare 控制台进入 **Workers & Pages → Create → Pages → Connect to Git**，选择 `liyu-elec/openwrt-releases`。

填写以下配置：

| 项目 | 值 |
| --- | --- |
| Production branch | `main` |
| Framework preset | `None` |
| Root directory | `/` |
| Build command | `bash scripts/build-site.sh` |
| Build output directory | `dist` |

项目名建议使用 `openwrt-apk`，这样默认地址为：

```text
https://openwrt-apk.pages.dev
```

首次部署后，先检查：

```sh
curl -I https://openwrt-apk.pages.dev/
curl -I https://openwrt-apk.pages.dev/aarch64_cortex-a53/base/packages.adb
```

## 2. 绑定自己的域名

推荐使用自己的域名，不要长期依赖 `pages.dev`。

1. 将域名接入 Cloudflare，并完成 NS 委托。
2. 进入 Pages 项目的 **Custom domains → Set up a custom domain**。
3. 输入例如 `apk.example.com`。
4. Cloudflare 会自动创建对应的 CNAME 记录；等待证书变为 Active。
5. 在 Pages 项目 **Settings → Environment variables** 中添加 Production 变量：

```text
SITE_URL=https://apk.example.com
```

6. 重新部署项目。`repositories.txt` 和 `build-info.json` 会使用新域名。

> 如果目标用户主要在中国大陆，Cloudflare 的海外节点并不能保证稳定的国内访问。使用中国大陆可稳定访问的自有域名，或后续接入国内 CDN/对象存储，仍然有必要。若使用国内节点服务，需按服务商要求完成备案。

## 3. 仓库结构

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
  cloudflare-pages.md
```

`dist/` 是构建产物，由 Pages 在云端生成，不要提交到 Git。

## 4. OpenWrt Actions 发布约定

`liyu-elec/openwrt` 的构建 Action 是 APK 的唯一权威来源。发布流程应为：

1. OpenWrt 构建脚本生成 `dist/apk/<feed>/`。
2. Action 克隆 `liyu-elec/openwrt-releases` 的 `main` 分支。
3. 对每个 feed 原子替换 `artifacts/aarch64_cortex-a53/<feed>/`，而不是叠加旧版本。
4. 提交并推送 `main`。
5. Cloudflare Pages 检测到提交后自动构建部署。

建议提交信息：

```text
artifacts: OpenWrt APK <short-sha>
```

GitHub Token 需要满足：

- 对 `liyu-elec/openwrt-releases` 有 **Contents: Read and write** 权限；
- Action 中配置 Git 提交身份，例如 `github-actions[bot]`；
- 如果同时继续发布 GitHub Release，可继续复用现有的 `RELEASE_TOKEN`。

不要手工维护 `artifacts/` 后长期覆盖 Action 输出。GitHub Releases 用于保留历史构建，`artifacts/` 只保存当前 Pages feed。

仓库附带已经验证过的 Action 补丁：[docs/openwrt-auto-publish.patch](openwrt-auto-publish.patch)。在 OpenWrt 源码仓库应用：

```sh
git apply /path/to/openwrt-releases/docs/openwrt-auto-publish.patch
sh -n scripts/ci/publish-release.sh
git add scripts/ci/publish-release.sh
git commit -m "ci: publish APK feed to Cloudflare Pages repository"
```

推送该提交后，下一次 `apk` 或 `both` 构建就会自动执行完整发布流程。

## 5. 首次迁移现有 Release

如果 Actions 尚未开始推送仓库，可执行一次性迁移。脚本会把 Release 中不规范的 APK 文件名恢复为 `包名-版本.apk`，确保与 `packages.adb` 中的包名和版本一致。

```sh
export APK_BIN=/path/to/openwrt/staging_dir/host/bin/apk

./scripts/import-github-release.sh apk-base-4ab304e base aarch64_cortex-a53
./scripts/import-github-release.sh apk-packages-4ab304e packages aarch64_cortex-a53
./scripts/import-github-release.sh apk-luci-4ab304e luci aarch64_cortex-a53
```

脚本需要本机安装 GitHub CLI，并且当前账号已登录 GitHub。迁移完成后，后续更新交给 OpenWrt Actions。

## 6. 发布私有 App

私有 App 同样由构建 Actions 推送，推荐使用独立的 `private` feed：

1. 在 OpenWrt 中构建并签名 APK。
2. 构建产物放入 `dist/apk/private/`，其中必须包含 APK 和匹配的 `packages.adb`。
3. Action 将整个目录同步到 `artifacts/aarch64_cortex-a53/private/`。
4. 推送 `main` 后 Pages 自动部署。

本地调试时可用 OpenWrt 宿主机 `apk` 工具重新生成索引：

```sh
APK_BIN=/path/to/openwrt/staging_dir/host/bin/apk \
  ./scripts/reindex.sh aarch64_cortex-a53
./scripts/build-site.sh
```

## 7. 设备使用

Pages 部署完成后，将自动生成的 `repositories.txt` 内容写入设备：

```sh
cat > /etc/apk/repositories.d/liyu-elec.list <<'EOF'
https://apk.example.com/aarch64_cortex-a53/base/packages.adb
https://apk.example.com/aarch64_cortex-a53/packages/packages.adb
https://apk.example.com/aarch64_cortex-a53/luci/packages.adb
https://apk.example.com/aarch64_cortex-a53/private/packages.adb
EOF

apk update
apk add private-demo
```

只有 `private/packages.adb` 实际存在时才添加私有 feed 那一行。

## 8. 25 MiB 限制

Cloudflare Pages 单个静态资源最大为 **25 MiB**。`scripts/build-site.sh` 会在发现超限 APK 时主动失败，避免不完整的 feed 被部署。

超过 25 MiB 的 APK 不建议拆分或关闭校验，应改为：

- APK 二进制存入 Cloudflare R2；
- `packages.adb` 继续由 Pages 提供；
- 使用 Pages Functions 按原 feed 路径代理 R2 对象，并正确处理 `HEAD`、`Range`、`ETag` 和缓存。

当前私有 App 如果只是 shell loader 加加密 payload，建议先确认最终 APK 大小；超过限制时再实施 R2 方案。

## 9. 常见问题

### `apk update` 找不到新版本

确认设备访问的是 Pages 域名，并检查缓存：

```sh
curl -I https://apk.example.com/aarch64_cortex-a53/private/packages.adb
apk update --force-refresh
```

### APK 下载返回 404

检查 APK 文件名是否严格为 `包名-版本.apk`。GitHub Release Asset 名称中的 `~` 曾被替换为 `.` 时，会导致索引按版本拼出的文件名与资产名不一致，应使用导入脚本恢复规范文件名。

### Pages 构建失败

1. 查看 Pages 部署日志。
2. 本地运行 `bash scripts/build-site.sh`。
3. 检查是否有 APK 超过 25 MiB，或 feed 缺少 `packages.adb`。

### Actions 没有更新 Pages

检查 OpenWrt Action 是否确实向 `openwrt-releases` 的 `main` 分支推送了提交，而不只是创建了 GitHub Release。Pages Git 集成只监听仓库提交，不会自动读取 Release Asset。

### 私有性说明

本 Pages 站点默认公开。当前模型适合“源码私有、加密后的 APK 公开分发”。如果连加密后的 APK 也不允许公开下载，需要额外增加 Cloudflare Access、签名 URL 或自定义鉴权，不能只把 GitHub 仓库设为私有。
