# Theos iOS Toolchain for Linux (`x86_64`)

A updated, relocatable **Apple Clang 21 + Swift 6.4.3 + `ld64-957.1` + `arm64e.x1` `libtapi`** cross-compilation toolchain for [Theos](https://theos.dev) on `x86_64` Linux to take advantage of newer architecture and hardware optimizations (tested on **Debian 14 forky** with **`iPhoneOS27.3.sdk`**).

Most prebuilt Linux Theos toolchains still ship LLVM/Clang 10–13 and older `ld64-609`/`libtapi 1100`, which fail on modern iOS SDK features (`DarwinFoundation*.modulemap`, `System/Library/SubFrameworks`, `__ENVIRONMENT_OS_VERSION_MIN_REQUIRED__`, and `arm64e.x1-ios` `.tbd` targets). This package combines official prebuilt Apple Swift/Clang components with up-to-date `apple-libtapi`, `cctools-port`/`ld64`, and `ldid`.

## Highlights

- **Native iOS 27.x SDK support**: Full Clang modules (`-fmodules` & `-fcxx-modules`), automatic `System/Library/SubFrameworks` discovery, and `arm64e.x1-ios` `.tbd` linking via `libtapi 1600.0.11.8` + `ld64-957.1`.
- **Apple Darwin `compiler-rt` included**: Ships `libclang_rt.ios.a` so `@available(iOS ..., *)` (`___isPlatformVersionAtLeast`) works cleanly when targeting earlier deployment versions.
- **Objective-C, Objective-C++, C/C++23, and Swift 6.4.3**: Ready for both UIKit/ObjC++ projects and Swift iOS projects.
- **Relocatable & compact**: Uses `$ORIGIN` `RUNPATH` and relocatable `clang`/`clang++` wrappers (~398 MB `.tar.xz`, ~2.3 GB extracted).

## Included Components

| Component | Version | Upstream Source |
| :--- | :--- | :--- |
| **Apple Clang & LLVM tools** | `21.0.0` | [swiftlang/swift](https://github.com/swiftlang/swift) (`swift-6.4.3-RELEASE-ubuntu26.04`) |
| **Swift & iOS Swift Runtime** | `6.4.3` | `swift-6.4.3-RELEASE-ubuntu26.04` + `swift-6.4.3-RELEASE-osx.pkg` |
| **Apple Darwin `compiler-rt`** | Clang 21 (`libclang_rt.ios.a`, etc.) | `swift-6.4.3-RELEASE-osx.pkg` |
| **`libtapi`** | `1600.0.11.8` (`arm64e.x1` TextAPI support) | [tpoechtrager/apple-libtapi](https://github.com/tpoechtrager/apple-libtapi) |
| **`ld64` & `cctools`** | `ld64-957.1`, `cctools-1035.1.102` | [tpoechtrager/cctools-port](https://github.com/tpoechtrager/cctools-port) |
| **`ldid`** | `v2.1.5-procursus8` (static `x86_64`) | [ProcursusTeam/ldid](https://github.com/ProcursusTeam/ldid) |

## Requirements

- **Architecture**: Linux `x86_64`
- **glibc**: `>= 2.38` (Debian 13 Trixie, Debian 14 Forky, Ubuntu 24.04 LTS, Ubuntu 26.04 LTS, Arch, Fedora 40+, etc.)
- **Runtime packages (Debian / Ubuntu)**:
  ```bash
  sudo apt update
  sudo apt install -y libtinfo6 libuuid1 libxml2-16 libzstd1 zlib1g xz-utils curl
  ```
  *(On Debian 13 / Ubuntu 24.04 where `libxml2` is packaged as `libxml2` instead of `libxml2-16`, `clang`, `ld64`, `cctools`, and `ldid` do not require `libxml2`; only `lld` links `libxml2.so.16`.)*

## Installation

1. Download `theos-ios-toolchain-clang21-swift6.4.3-ld64-957.1-linux-x86_64.tar.xz` and `SHA256SUMS.txt` from the **Releases** page.
2. Verify the archive checksum:
   ```bash
   sha256sum -c SHA256SUMS.txt
   ```
3. Back up any existing Linux toolchain and extract into `$THEOS/toolchain/`:
   ```bash
   : "${THEOS:=$HOME/theos}"
   mkdir -p "$THEOS/toolchain"
   [ -d "$THEOS/toolchain/linux" ] && mv "$THEOS/toolchain/linux" "$THEOS/toolchain/linux.bak"
   tar -xJf theos-ios-toolchain-clang21-swift6.4.3-ld64-957.1-linux-x86_64.tar.xz -C "$THEOS/toolchain/"
   ```
4. Verify installation:
   ```bash
   "$THEOS/toolchain/linux/iphone/bin/clang" --version
   "$THEOS/toolchain/linux/iphone/bin/ld" -v
   "$THEOS/toolchain/linux/iphone/bin/otool" --version
   ```

## Rebuilding from Upstream Components

This repository includes [build-toolchain.sh](./build-toolchain.sh) to reproduce or update the toolchain archive from official upstream prebuilts (`swift.org`, `ProcursusTeam/ldid`) plus a fast (~1 min) local build of `apple-libtapi` and `cctools-port`:

```bash
# Build dependencies on Debian / Ubuntu:
sudo apt install -y build-essential cmake ninja-build autoconf automake libtool \
    pkg-config git curl libarchive-tools xz-utils uuid-dev libssl-dev \
    libtinfo-dev zlib1g-dev libzstd-dev libxml2-dev

./build-toolchain.sh
```

Environment overrides supported by `build-toolchain.sh`:
- `SWIFT_VER` (default: `6.4.3`)
- `SWIFT_LINUX_DISTRO` (default: `ubuntu26.04`)
- `LDID_TAG` (default: `v2.1.5-procursus8`)


## License & Attribution

- The packaging scripts and documentation in this repository are licensed under the [MIT License](./LICENSE).
- The redistributed toolchain binaries are governed by their respective upstream open-source licenses — see [THIRD_PARTY_LICENSES.md](./THIRD_PARTY_LICENSES.md) for full details and source attribution.
- Inspired by [kabiroberai/swift-toolchain-linux](https://github.com/kabiroberai/swift-toolchain-linux) and [Theos](https://github.com/theos/theos).
