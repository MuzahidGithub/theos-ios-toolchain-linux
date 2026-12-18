# Third-Party Licenses & Source Attribution

The packaged `theos-ios-toolchain-clang21-swift6.4.3-ld64-957.1-linux-x86_64.tar.xz` archive bundles binaries and runtime libraries from the following upstream open-source projects. Each component remains governed by its own upstream license.

---

## 1. Swift, Apple Clang, LLVM, LLD, and Compiler-RT (`swift-6.4.3-RELEASE`)
- **Upstream Source**:
  - https://github.com/swiftlang/swift (`swift-6.4.3-RELEASE`)
  - https://github.com/swiftlang/llvm-project (`swift-6.4.3-RELEASE`, Clang/LLVM `21.0.0`)
  - Official releases: https://www.swift.org/download/
- **License**: Apache License v2.0 with Runtime Library Exception / LLVM Exception
  - https://swift.org/LICENSE.txt
  - https://llvm.org/LICENSE.txt

## 2. `apple-libtapi` (`1600.0.11.8` with `arm64e.x1` support)
- **Upstream Source**: https://github.com/tpoechtrager/apple-libtapi
- **License**: Apache License v2.0 with LLVM Exception (University of Illinois / NCSA Open Source License for legacy portions)
  - https://github.com/tpoechtrager/apple-libtapi/blob/main/LICENSE.TXT

## 3. `cctools-port` (`cctools-1035.1.102` and `ld64-957.1`)
- **Upstream Source**: https://github.com/tpoechtrager/cctools-port
- **License**: Apple Public Source License (APSL) Version 2.0 (with portions under GPL / BSD licenses as documented in the upstream repository)
  - https://github.com/tpoechtrager/cctools-port/blob/master/cctools/APPLE_LICENSE

## 4. `ldid` (`v2.1.5-procursus8`)
- **Upstream Source**: https://github.com/ProcursusTeam/ldid (tag `v2.1.5-procursus8`)
- **License**: GNU General Public License v3.0 (GPL-3.0)
  - https://github.com/ProcursusTeam/ldid/blob/main/LICENSE
  - Corresponding source code is available directly from the upstream release tag at https://github.com/ProcursusTeam/ldid/releases/tag/v2.1.5-procursus8.
