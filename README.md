# FFmpeg Static Auto-Builds

Static Windows (x86_64) and Linux (x86_64) Builds of ffmpeg master and latest release branch.

Windows builds are targetting Windows 7 and newer, provided UCRT is installed.
The minimum supported version is Windows 10 22H2, no guarantees on anything older.

Linux builds are targetting RHEL/CentOS 8 (glibc-2.28 + linux-4.18) and anything more recent.

## Auto-Builds

Builds run daily at 12:00 UTC (or GitHubs idea of that time) and are automatically released on success.

**Auto-Builds run ONLY for win(arm)64 and linux(arm)64. There are no win32/x86 auto-builds, though you can produce win32 builds yourself following the instructions below.**

### Release Retention Policy

- The last build of each month is kept for two years.
- The last 14 daily builds are kept.
- The special "latest" build floats and provides consistent URLs always pointing to the latest build.

## Package List

For a list of included dependencies check the scripts.d directory.
Every file corresponds to its respective package.

## Debian packages (.deb)

Each Linux release also ships per-branch `ffmpegX.Y-static_<version>_<arch>.deb`
files (amd64/arm64) built from the same static tarballs, e.g.
`ffmpeg9.0-static_9.0.3-20261214_amd64.deb`. Each installs under its own
`/opt/ffmpegX.Y-static`, so different majors — and any distro ffmpeg —
all live side-by-side; nothing is overwritten and no system package is
removed:

```sh
sudo dpkg -i ffmpeg9.0-static_9.0.3-20261214_amd64.deb \
              ffmpeg8.1-static_8.1.4-20261214_amd64.deb
/opt/ffmpeg9.0-static/bin/ffmpeg -version   # static 9.0
/opt/ffmpeg8.1-static/bin/ffmpeg -version   # static 8.1, in parallel
ffmpeg -version                             # distro build, untouched
sudo dpkg -r ffmpeg9.0-static               # clean remove
```

Upgrading within a branch is a reinstall of the newer `.deb`
(e.g. `8.1.3` → `8.1.4`). Man pages and presets ship inside the `/opt`
tree (`man -M /opt/ffmpeg9.0-static/man ffmpeg`); package docs are in
`/usr/share/doc/ffmpegX.Y-static`.

## How to make a build

### Prerequisites

* bash
* docker

### Build Image

* `./makeimage.sh target variant [addin [addin] [addin] ...]`

### Build FFmpeg

* `./build.sh target variant [addin [addin] [addin] ...]`

On success, the resulting zip file will be in the `artifacts` subdir.

### Targets, Variants and Addins

Available targets:
* `win64` (x86_64 Windows)
* `win32` (x86 Windows)
* `linux64` (x86_64 Linux, glibc>=2.28, linux>=4.18)
* `linuxarm64` (arm64 (aarch64) Linux, glibc>=2.28, linux>=4.18)

The linuxarm64 target will not build some dependencies due to lack of arm64 (aarch64) architecture support or cross-compiling restrictions.

* `davs2` and `xavs2`: aarch64 support is broken.
* `libmfx` and `libva`: Library for Intel QSV, so there is no aarch64 support.

Available variants:
* `gpl` Includes all dependencies, even those that require full GPL instead of just LGPL.
* `lgpl` Lacking libraries that are GPL-only. Most prominently libx264 and libx265.
* `nonfree` Includes fdk-aac in addition to all the dependencies of the gpl variant.
* `gpl-shared` Same as gpl, but comes with the libav* family of shared libs instead of pure static executables.
* `lgpl-shared` Same again, but with the lgpl set of dependencies.
* `nonfree-shared` Same again, but with the nonfree set of dependencies.

All of those can be optionally combined with any combination of addins:
* `4.4`/`5.0`/`5.1`/`6.0`/`6.1`/`7.0`/`7.1`/`8.0`/`8.1`/`9.0` to build from the respective release branch instead of master.
* `debug` to not strip debug symbols from the binaries. This increases the output size by about 250MB.
* `lto` build all dependencies and ffmpeg with -flto=auto (HIGHLY EXPERIMENTAL, broken for Windows, sometimes works for Linux)
