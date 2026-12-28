# Prebuilt packages

A new upstream release tag starts three build workflows; each one attaches its packages to the
matching release. The daily sync is what dispatches them.

| Platform | Runner | Architecture | Files |
| --- | --- | --- | --- |
| Linux | `ubuntu-22.04` | x86_64 | `.deb`, `.pkg.tar.zst`, `.tar.gz`, `.AppImage` |
| Linux | `ubuntu-24.04-arm` | aarch64 | `.pkg.tar.zst`, `.tar.gz` |
| macOS | `macos-15` | Apple Silicon | `quiet-md-<ver>-macos-arm64-unsigned.zip` |
| macOS | `macos-15` | Intel (cross) | `quiet-md-<ver>-macos-x86_64-unsigned.zip` |
| Windows | `windows-2022` | x64 | `quiet-md-<ver>-windows-x64-setup.exe` |
| Windows | `windows-2022` | arm64 (experimental, non-blocking) | `quiet-md-<ver>-windows-arm64-setup.exe` |

## Which package for which distribution

| Distribution | Package | Install |
| --- | --- | --- |
| Debian / Ubuntu / Mint / Pop!_OS | `quiet-md_<ver>_<arch>.deb` | `sudo apt install ./quiet-md_*.deb` |
| Arch / Manjaro / EndeavourOS / CachyOS | `quiet-md-<ver>-1-<arch>.pkg.tar.zst` | `sudo pacman -U ./quiet-md-*.pkg.tar.zst` |
| Any Linux, no install | `quiet-md-<ver>-x86_64.AppImage` | `chmod +x` then run |
| Any Linux, portable tree | `quiet-md-<ver>-linux-<arch>.tar.gz` | unpack and run `bin/quiet_md` |
| macOS | `quiet-md-<ver>-macos-<arch>-unsigned.zip` | right-click → Open on first launch |
| Windows | `quiet-md-<ver>-windows-<arch>-setup.exe` | run the installer |

The Arch package is assembled by `scripts/package-arch.sh` on the Ubuntu runner:
a `.pkg.tar.zst` is just a zstd-compressed tar with a `.PKGINFO` at its root, so
`pacman -U` accepts it even though it was not built on Arch. Its dependency
names are Arch's (`fontconfig`, `freetype2`, `libxkbcommon`, `libxcb`,
`wayland`, `vulkan-icd-loader`, `openssl`, …).

## What the packages are

* **Linux `.deb`** — `scripts/package-deb.sh` reads the binary's `NEEDED`
  entries and maps them onto packages with `dpkg -S`, so the control file names
  what was actually linked instead of a guessed table. Runtime dependencies are
  fontconfig, freetype, xkbcommon(+x11), xcb, Wayland client, Vulkan loader and
  OpenSSL; the GPU driver and fonts stay system-provided.
* **Linux tarball** — `scripts/package-linux.sh`, an FHS tree plus a desktop
  entry and a 512×512 icon.
* **AppImage** — `scripts/package-appimage.sh`, only on x86_64: the pinned
  `linuxdeploy` tooling has no reliable arm64 story.
* **macOS ZIPs** — `scripts/release.sh` with `SIGNING_IDENTITY=-`, i.e. ad-hoc
  signed. They run locally after a right-click → Open; they are not notarized
  and `publish-downloads.sh` refuses them on purpose.
* **Windows installer** — `scripts/package-windows.ps1` with Inno Setup 6 from
  the `windows-2022` image; unsigned, so SmartScreen asks once.

## Requirements on the target machine

Linux builds are made on Ubuntu 22.04, so the floor is glibc 2.35 with the
packages listed above. The binary is dynamically linked by design; run
`ldd quiet_md` to see exactly what a given package needs. A Vulkan-capable
driver is required at runtime (Mesa on ARM devices works).

## Building locally

```sh
cargo build --release --locked          # quick everyday build / tests
scripts/package-deb.sh                  # Linux .deb
scripts/package-linux.sh                # Linux tarball
scripts/package-appimage.sh             # Linux AppImage (x86_64)
scripts/release.sh                      # macOS ZIP (needs a Developer ID for a real release)
scripts/package-windows.ps1             # Windows installer (needs Inno Setup 6)
```

## Automatic upstream sync

`sync-upstream.yml` runs daily at 00:00 Asia/Shanghai and on demand. **Only upstream release tags
(`vX.Y.Z`) are followed** — upstream's `main` branch is not tracked.

* `main` is a snapshot of the newest upstream release tag's tree plus this
  fork's overlay files (`scripts/fork-overlay.txt`), committed with the
  upstream tag commit as second parent so changelogs still work.
* Source changes to upstream files, when the fork needs any, live in
  `patches/stable/` as
  `git format-patch` files. Before pushing a snapshot the sync script replays the
  patch set with `git am -3` in a scratch worktree; if upstream changed or
  absorbed a patch, the sync fails with the offending files instead of
  publishing an empty release. The build workflows replay the same patch set
  before compiling.
  The fork keeps one Linux PDF stability patch:
  `0001-linux-webkit-software-rendering.patch`. It disables WebKit hardware
  acceleration in the WebKitGTK PDF helper, preventing an abort when a Wayland
  driver (notably NVIDIA) cannot create an OpenGL context. The old duplicate
  WebKitGTK PDF implementation was removed after upstream added its own in v0.2.14.
* Overlay files are copied from `main`, never merged, so this fork's workflows,
  packaging scripts and docs cannot conflict with upstream's own files.
* A `v<version>` tag is then created on the snapshot commit and the three build
  workflows are dispatched; their assets attach to that tag's release.

To sync by hand:

```sh
gh workflow run sync-upstream.yml --repo mlfc666/quiet-md-builds
# or force a rebuild without new upstream tags
gh workflow run sync-upstream.yml --repo mlfc666/quiet-md-builds -f force=true
```

To regenerate a patch from local commits, apply the series to the baseline and
run `scripts/gen-fork-patches.sh patches/stable`.
