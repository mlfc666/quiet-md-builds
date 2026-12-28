# 构建与下载 · Builds

这个仓库是 [s1dashu/quiet-md](https://github.com/s1dashu/quiet-md) 的自动构建镜像：
**只跟上游的正式 tag 版本**（`v0.2.13` 这样的 release），不跟上游 `main` 的每日提交。

## 分支是怎么工作的

| 分支 | 内容 |
| --- | --- |
| `main` | 上游最新正式 tag 的树 + 本仓库自有文件（`scripts/fork-overlay.txt`），正式版从这里构建 |

`sync-upstream.yml` 每天北京时间 00:00 检查一次上游有没有新 tag：有就把它快照进 `main`
（不合并上游历史，只取 tree），在推送前先验证 `patches/stable/*.patch`
能在该基线上用 `git am -3` 重放，然后创建/更新同名 tag 并触发三个平台的构建。
上游改写历史、补丁被上游吸收，都不会让合并卡死；补丁打不上时同步或构建会明确失败。

本仓库目前只保留一条 Linux PDF 稳定性补丁：
`patches/stable/0001-linux-webkit-software-rendering.patch`。上游 `v0.2.14` 已经自带
WebKitGTK PDF 导出（`src/printing/webkit.rs`），旧补丁已经删除；当前补丁只让 PDF helper
禁用 WebKit 硬件加速，避免 Wayland/NVIDIA 无 OpenGL context 时崩溃。补丁放在
`patches/stable/` 里，构建时由
`scripts/apply-fork-patches.sh` 重放；fork 自己新增的文件通过 `scripts/fork-overlay.txt`
在快照时覆盖进去。详见 [patches/README.md](patches/README.md)。

## 下载

在 [Releases](../../releases) 页面，标着 **Latest** 的是最新正式版。

每个平台都有对应的包（macOS `.zip`、Windows `setup.exe`、Linux `.deb` / `.tar.gz` / `.AppImage` / Arch 包），旁边的 `.sha256` 是校验文件：

```bash
sha256sum -c quiet-md-0.1.15-linux-x86_64.tar.gz.sha256
```

## 请注意

- **都没有签名、没有公证。** 这些包由 CI 构建，没有 Developer ID 证书，也没有 Windows 代码签名证书。
  macOS 首次打开请右键 →「打开」；Windows 可能弹出 SmartScreen。
- **不支持应用内自动更新。** 更新信息由上游的服务器提供，这里的构建不在其中；升级请直接下载新版覆盖安装。
- 构建日志都在 Actions 页面。旧的每日 pre-release 已停止生成并保留为历史记录，最新稳定版始终看 Latest。

## 工作流在这里

| 文件 | 作用 |
| --- | --- |
| `.github/workflows/sync-upstream.yml` | 每天北京时间 00:00 检查上游 release tag；有新的就快照到 `main`、验证补丁并触发正式构建 |
| `.github/workflows/build-{linux,macos,windows}.yml` | 真正的编译与打包，构建前应用 `patches/stable/` 补丁集 |
| `scripts/sync-upstream.sh` | 按「上游 tag 树 + `scripts/fork-overlay.txt`」快照 `main`，并在推送前验证补丁可应用 |
| `scripts/apply-fork-patches.sh` | 在 CI 工作区用 `git am -3` 顺序应用补丁；冲突即失败并列文件 |
| `scripts/fork-overlay.txt` | fork 自有文件清单（workflow、文档、打包脚本），不参与上游合并 |
| `patches/stable/` | 相对上游正式版的补丁集 |
