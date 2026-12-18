#!/usr/bin/env bash
#
# Reproducibly assembles and packs a modern Theos Linux (x86_64) iOS cross-toolchain:
#   - Apple Clang 21 + Swift 6.4.3 (prebuilt from swift.org)
#   - Apple Darwin compiler-rt (libclang_rt.ios.a) + iOS Swift runtime (from swift.org macOS pkg)
#   - tpoechtrager/apple-libtapi (with arm64e.x1 TextAPI support for iOS 27.3+ SDKs)
#   - tpoechtrager/cctools-port (cctools-1035.1.102 + ld64-957.1, relocatable $ORIGIN RUNPATH)
#   - ProcursusTeam/ldid (prebuilt static Linux x86_64)
#
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
SWIFT_VER="${SWIFT_VER:-6.4.3}"
SWIFT_LINUX_DISTRO="${SWIFT_LINUX_DISTRO:-ubuntu26.04}"
SWIFT_LINUX_SLUG="${SWIFT_LINUX_DISTRO//./}"
LDID_TAG="${LDID_TAG:-v2.1.5-procursus8}"
JOBS="${JOBS:-$(nproc)}"

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/theos-tc-build.XXXXXX")"
trap 'rm -rf "${WORK_DIR}"' EXIT

echo "==> Working directory: ${WORK_DIR}"
echo "==> Swift version:     ${SWIFT_VER} (${SWIFT_LINUX_DISTRO})"
echo "==> ldid tag:          ${LDID_TAG}"
echo "==> Parallel jobs:     ${JOBS}"

# ------------------------------------------------------------------------------
# 1. Stream-extract official Swift Linux toolchain and prune Linux IDE/debugger bloat
# ------------------------------------------------------------------------------
echo "==> Downloading and extracting Swift ${SWIFT_VER} (${SWIFT_LINUX_DISTRO})..."
mkdir -p "${WORK_DIR}/swift-linux"
curl -fL "https://download.swift.org/swift-${SWIFT_VER}-release/${SWIFT_LINUX_SLUG}/swift-${SWIFT_VER}-RELEASE/swift-${SWIFT_VER}-RELEASE-${SWIFT_LINUX_DISTRO}.tar.gz" \
    | tar -xz -C "${WORK_DIR}/swift-linux"

SROOT="${WORK_DIR}/swift-linux/swift-${SWIFT_VER}-RELEASE-${SWIFT_LINUX_DISTRO}/usr"
CLANG_MAJOR="$("${SROOT}/bin/clang" -dumpversion | cut -d. -f1)"
echo "==> Detected Apple Clang major version: ${CLANG_MAJOR}"

rm -rf \
    "${SROOT}/bin/lldb" "${SROOT}/bin/lldb-argdumper" "${SROOT}/bin/lldb-dap" "${SROOT}/bin/lldb-server" \
    "${SROOT}/bin/sourcekit-lsp" "${SROOT}/bin/docc" "${SROOT}/bin/clangd" "${SROOT}/bin/wasmkit" \
    "${SROOT}/bin/swift-format" "${SROOT}/bin/swift-package" "${SROOT}/bin/swift-build" \
    "${SROOT}/bin/swift-run" "${SROOT}/bin/swift-test" "${SROOT}/bin/swift-package-collection" \
    "${SROOT}/bin/swift-package-registry" "${SROOT}/bin/swift-experimental-sdk" \
    "${SROOT}/bin/swift-sdk" "${SROOT}/bin/swift-build-tool" \
    "${SROOT}/lib/liblldb.so"* "${SROOT}/lib/libsourcekitdInProc.so"* \
    "${SROOT}/lib/libclang.so"* "${SROOT}/lib/libSwiftSourceKit"* \
    "${SROOT}/lib/swift_static" "${SROOT}/lib/python"* \
    "${SROOT}/lib/swift/pm" "${SROOT}/lib/swift/Framework" "${SROOT}/share/docc" "${SROOT}/share/man"

# ------------------------------------------------------------------------------
# 2. Build tpoechtrager/apple-libtapi (arm64e.x1 TextAPI support)
# ------------------------------------------------------------------------------
echo "==> Cloning and building apple-libtapi..."
CCTOOLS_OUT="${WORK_DIR}/cctools-out"
mkdir -p "${WORK_DIR}/src" "${CCTOOLS_OUT}"
git clone --depth 1 https://github.com/tpoechtrager/apple-libtapi.git "${WORK_DIR}/src/apple-libtapi"
(
    cd "${WORK_DIR}/src/apple-libtapi"
    CC="${SROOT}/bin/clang" \
    CXX="${SROOT}/bin/clang++" \
    INSTALLPREFIX="${CCTOOLS_OUT}" \
    NINJA=1 \
    JOBS="${JOBS}" \
    ./build.sh
    INSTALLPREFIX="${CCTOOLS_OUT}" ./install.sh
)
rm -rf "${WORK_DIR}/src/apple-libtapi"

# ------------------------------------------------------------------------------
# 3. Build tpoechtrager/cctools-port (cctools + ld64) using Swift's libdispatch
# ------------------------------------------------------------------------------
echo "==> Cloning and building cctools-port (ld64 + cctools)..."
git clone --depth 1 https://github.com/tpoechtrager/cctools-port.git "${WORK_DIR}/src/cctools-port"

DISP_DIR="${WORK_DIR}/dispatch-stage"
mkdir -p "${DISP_DIR}/include" "${DISP_DIR}/lib"
cp -a "${SROOT}/lib/swift/dispatch" "${DISP_DIR}/include/"
[ -d "${SROOT}/lib/swift/Block" ] && cp -a "${SROOT}/lib/swift/Block" "${DISP_DIR}/include/"
[ -d "${SROOT}/lib/swift/os" ] && cp -a "${SROOT}/lib/swift/os" "${DISP_DIR}/include/"
[ -f "${SROOT}/lib/swift/Block/Block.h" ] && cp -f "${SROOT}/lib/swift/Block/Block.h" "${DISP_DIR}/include/Block.h"
cp -a "${SROOT}/lib/swift/linux/libdispatch.so" "${SROOT}/lib/swift/linux/libBlocksRuntime.so" "${DISP_DIR}/lib/"
cp -a "${SROOT}/lib/swift/linux/libdispatch.so" "${SROOT}/lib/swift/linux/libBlocksRuntime.so" "${CCTOOLS_OUT}/lib/"

mkdir -p "${WORK_DIR}/src/cctools-build"
(
    cd "${WORK_DIR}/src/cctools-port/cctools"
    [ -f configure ] || ./autogen.sh
    cd "${WORK_DIR}/src/cctools-build"
    CC="${SROOT}/bin/clang" \
    CXX="${SROOT}/bin/clang++" \
    CFLAGS="-O2" \
    CXXFLAGS="-O2" \
    CPPFLAGS="-I${DISP_DIR}/include" \
    LDFLAGS="-L${DISP_DIR}/lib -Wl,-rpath,\$\$ORIGIN/../lib -Wl,-rpath,\$\$ORIGIN/../lib/swift/linux" \
    "${WORK_DIR}/src/cctools-port/cctools/configure" \
        --prefix="${CCTOOLS_OUT}" \
        --target=arm64-apple-darwin \
        --program-prefix="" \
        --with-libtapi="${CCTOOLS_OUT}" \
        --with-libdispatch="${DISP_DIR}" \
        --with-libblocksruntime="${DISP_DIR}"
    make -j "${JOBS}"
    make install
)
rm -rf "${WORK_DIR}/src" "${DISP_DIR}"

# Ensure ld's DT_RUNPATH is clean and relocatable ($ORIGIN/../lib:$ORIGIN/../lib/swift/linux)
python3 - "${CCTOOLS_OUT}/bin/ld" << 'PY'
import sys, subprocess
path = sys.argv[1]
out = subprocess.check_output(["readelf", "-d", path], text=True)
for line in out.splitlines():
    if "RUNPATH" in line or "RPATH" in line:
        cur = line.split("[", 1)[1].rsplit("]", 1)[0]
        target = "$ORIGIN/../lib:$ORIGIN/../lib/swift/linux"
        if cur != target and len(target) <= len(cur):
            with open(path, "rb") as f:
                data = bytearray(f.read())
            old_b = cur.encode() + b"\x00"
            new_b = target.encode() + b"\x00"
            idx = data.find(old_b)
            if idx != -1:
                data[idx:idx+len(old_b)] = new_b + b"\x00" * (len(old_b) - len(new_b))
                with open(path, "wb") as f:
                    f.write(data)
PY

LD64_VER="$("${CCTOOLS_OUT}/bin/ld" -v 2>&1 | awk -F'ld64-' '/PROJECT:ld64-/{print $2; exit}')"
echo "==> Built ld64-${LD64_VER}"

# ------------------------------------------------------------------------------
# 4. Selectively extract Apple Darwin compiler-rt & iOS Swift runtime from macOS pkg
# ------------------------------------------------------------------------------
echo "==> Downloading Swift ${SWIFT_VER} macOS pkg for Darwin runtime libs..."
curl -fL "https://download.swift.org/swift-${SWIFT_VER}-release/xcode/swift-${SWIFT_VER}-RELEASE/swift-${SWIFT_VER}-RELEASE-osx.pkg" \
    -o "${WORK_DIR}/mac.pkg"

mkdir -p "${WORK_DIR}/mac"
PAYLOAD_MEMBER="$(bsdtar -tf "${WORK_DIR}/mac.pkg" | grep 'Payload$' | head -1)"
bsdtar -xOf "${WORK_DIR}/mac.pkg" "${PAYLOAD_MEMBER}" | bsdtar -xf - -C "${WORK_DIR}/mac" \
    --include='usr/lib/clang/*/lib/darwin/*' \
    --include='usr/lib/swift/iphoneos*' \
    --include='usr/lib/swift/iphonesimulator*' \
    --include='usr/lib/swift/apinotes*' \
    --include='usr/lib/swift/swiftToCxx*' \
    --include='usr/lib/swift/_InternalSwiftScan*' \
    --include='usr/include*' \
    || true
rm -f "${WORK_DIR}/mac.pkg"
find "${WORK_DIR}/mac" -name '._*' -delete

# ------------------------------------------------------------------------------
# 5. Fetch prebuilt ProcursusTeam/ldid
# ------------------------------------------------------------------------------
echo "==> Downloading ProcursusTeam/ldid (${LDID_TAG})..."
curl -fL "https://github.com/ProcursusTeam/ldid/releases/download/${LDID_TAG}/ldid_linux_x86_64" \
    -o "${WORK_DIR}/ldid"
chmod +x "${WORK_DIR}/ldid"

# ------------------------------------------------------------------------------
# 6. Assemble Theos linux/{host,iphone} layout
# ------------------------------------------------------------------------------
echo "==> Assembling Theos toolchain layout..."
STAGE="${WORK_DIR}/stage"
mkdir -p "${STAGE}/linux"
mv "${SROOT}" "${STAGE}/linux/host"

mkdir -p "${STAGE}/linux/host/lib/clang/${CLANG_MAJOR}/lib/darwin"
cp -a "${WORK_DIR}/mac/usr/lib/clang/${CLANG_MAJOR}/lib/darwin/"* \
    "${STAGE}/linux/host/lib/clang/${CLANG_MAJOR}/lib/darwin/"

(
    cd "${STAGE}"
    link_file() {
        local src="$1"
        local usr_path="${src#linux/host/}"
        local iphone_path="linux/iphone/${usr_path}"
        mkdir -p "$(dirname "${iphone_path}")"
        local cur="${usr_path}"
        local rel="../"
        while [[ "${cur}" = */* ]]; do
            cur="${cur%/*}"
            rel="../${rel}"
        done
        ln -sf "${rel}host/${usr_path}" "${iphone_path}"
    }
    export -f link_file
    find linux/host \( -path 'linux/host/bin/*' -o -path 'linux/host/libexec/*' -o -path 'linux/host/local/*' -o -path 'linux/host/share/*' -o -path 'linux/host/lib/*' \) -and -not -type d -print0 \
        | xargs -0 -I{} bash -c 'link_file "$@"' _ {}
)

rm -rf "${STAGE}/linux/iphone/lib/swift"
mkdir -p "${STAGE}/linux/iphone/lib/swift"
cp -a "${WORK_DIR}/mac/usr/lib/swift/"* "${STAGE}/linux/iphone/lib/swift/"
rm -rf "${STAGE}/linux/iphone/lib/swift/clang"
ln -s "../clang/${CLANG_MAJOR}" "${STAGE}/linux/iphone/lib/swift/clang"
ln -s "../../../host/lib/swift/host" "${STAGE}/linux/iphone/lib/swift/host"
ln -s "../../../host/lib/swift/linux" "${STAGE}/linux/iphone/lib/swift/linux"

rm -rf "${STAGE}/linux/iphone/include"
cp -a "${WORK_DIR}/mac/usr/include" "${STAGE}/linux/iphone/include"

for f in "${CCTOOLS_OUT}/bin/"*; do
    base="$(basename "$f")"
    rm -f "${STAGE}/linux/iphone/bin/${base}"
    cp -a "$f" "${STAGE}/linux/iphone/bin/${base}"
done
for f in "${CCTOOLS_OUT}/lib/"*; do
    base="$(basename "$f")"
    rm -f "${STAGE}/linux/iphone/lib/${base}"
    cp -a "$f" "${STAGE}/linux/iphone/lib/${base}"
done

rm -f "${STAGE}/linux/iphone/bin/ldid" "${STAGE}/linux/iphone/bin/ldid2"
cp -a "${WORK_DIR}/ldid" "${STAGE}/linux/iphone/bin/ldid"
ln -s ldid "${STAGE}/linux/iphone/bin/ldid2"

# Relocatable clang/clang++ wrappers passing -B"${DIR}" so Clang always invokes iphone/bin/ld
rm -f "${STAGE}/linux/iphone/bin/clang" "${STAGE}/linux/iphone/bin/clang++"
cat > "${STAGE}/linux/iphone/bin/clang" <<EOF
#!/usr/bin/env bash
DIR="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")" && pwd)"
exec -a "\${DIR}/clang" "\${DIR}/../../host/bin/clang-${CLANG_MAJOR}" -B"\${DIR}" "\$@"
EOF
cat > "${STAGE}/linux/iphone/bin/clang++" <<EOF
#!/usr/bin/env bash
DIR="\$(cd "\$(dirname "\${BASH_SOURCE[0]}")" && pwd)"
exec -a "\${DIR}/clang++" "\${DIR}/../../host/bin/clang-${CLANG_MAJOR}" -B"\${DIR}" "\$@"
EOF
chmod +x "${STAGE}/linux/iphone/bin/clang" "${STAGE}/linux/iphone/bin/clang++"

ARCHIVE_NAME="theos-ios-toolchain-clang${CLANG_MAJOR}-swift${SWIFT_VER}-ld64-${LD64_VER}-linux-x86_64.tar.xz"
echo "==> Packing ${ROOT_DIR}/${ARCHIVE_NAME}..."
tar -C "${STAGE}" -cf - linux | xz -T0 -6 > "${ROOT_DIR}/${ARCHIVE_NAME}"
(cd "${ROOT_DIR}" && sha256sum "${ARCHIVE_NAME}" > SHA256SUMS.txt)

ls -lh "${ROOT_DIR}/${ARCHIVE_NAME}"
cat "${ROOT_DIR}/SHA256SUMS.txt"
