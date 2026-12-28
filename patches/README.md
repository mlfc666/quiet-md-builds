# 自定义补丁 · patch series

本目录是 quiet-md-builds 相对上游 [s1dashu/quiet-md](https://github.com/s1dashu/quiet-md) 的源码补丁，
按 MindustryX 的 patch-first 方式维护：补丁是 `git format-patch` 生成的 `.patch` 文件，
构建时在固定上游基线的工作区里按文件名顺序用 `git am -3` 重放。

| 目录 | 用在哪些构建 | 示例 |
| --- | --- | --- |
| `stable/` | 所有正式版 `v<version>` tag | `patches/stable/0001-linux-webkit-software-rendering.patch` |

规则：

- 每条补丁对应上游代码（`src/`、`crates/`、`Cargo.toml`、`Cargo.lock`、`packaging/`）的一处改动，
  文件名以四位序号开头，顺序即依赖顺序。
- 默认用上游原样文件，fork 只通过补丁修改上游代码；fork 自己新增、不覆盖上游的文件放在
  `scripts/fork-overlay.txt` 里，由同步脚本从 `main` 覆盖进快照分支。
- 上游已经合并同类实现时，要把对应补丁从 `stable/` 删掉。原来的
  `0001-linux-webkitgtk-pdf.patch` 已在上游 `v0.2.14`（`src/printing/webkit.rs`，
  提交 `a60e455c`）后被删除。当前 `0001-linux-webkit-software-rendering.patch`
  只修复 Wayland/NVIDIA 无 OpenGL context 时 PDF helper 崩溃，禁用 WebKit 硬件加速，
  不改上游的 WebKitGTK 功能。
- 本仓库只跟上游正式 tag，不跟上游 `main`；因此补丁只需在发版的 tag 上可应用。
- `scripts/sync-upstream.sh` 在推快照分支前会在临时工作树里真正重放对应补丁集；
  打不上就让同步失败，不会发布一个构建必然失败的 tag。
- 需要从已应用的提交重新导出补丁时运行 `scripts/gen-fork-patches.sh [out-dir]`；
  它会以当前分支最近的 `.upstream-baseline` 快照为基线导出之后的源码提交。
