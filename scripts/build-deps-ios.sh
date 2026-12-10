#!/usr/bin/env bash
# Cross-compiles KOReader native iOS ARM64 dependencies on macOS using Xcode iOS SDK:
#   - Uses hezi/koreader-base-ios (`make TARGET=ios`) for libkoreader-monolibtic.dylib,
#     LuaJIT (interpreter-only, -DLUAJIT_DISABLE_JIT), and SDL3 (Metal/UIKit).
#   - Copies headers, static libs, and dylibs into build/ios-deps/ for XcodeGen.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEPS_OUT="${ROOT_DIR}/build/ios-deps"
BASE_SRC="${ROOT_DIR}/build/koreader-base-ios"

if [ "$(uname -s)" != "Darwin" ]; then
    echo "ERROR: iOS native dependencies must be compiled on macOS with Xcode."
    exit 1
fi

SDK_PATH="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "[build-deps-ios] Using iOS SDK: ${SDK_PATH}"

mkdir -p "${DEPS_OUT}/include" "${DEPS_OUT}/lib" "${DEPS_OUT}/frameworks"

# Clone or update hezi/koreader-base-ios (iOS-aware fork of koreader-base)
if [ ! -d "${BASE_SRC}/.git" ]; then
    echo "[build-deps-ios] Cloning hezi/koreader-base-ios..."
    git clone --depth 1 https://github.com/hezi/koreader-base-ios.git "${BASE_SRC}"
fi

pushd "${BASE_SRC}" >/dev/null
    echo "[build-deps-ios] Building koreader-base for TARGET=ios (arm64-apple-ios)..."
    make TARGET=ios -j"$(sysctl -n hw.ncpu)"

    # Locate built artifacts under build/arm64-apple-ios*
    BUILD_SUBDIR="$(find build -maxdepth 1 -type d -name '*ios*' | head -n 1)"
    if [ -z "${BUILD_SUBDIR}" ]; then
        echo "ERROR: Could not find iOS build output directory in ${BASE_SRC}/build"
        ls -la build || true
        exit 1
    fi
    echo "[build-deps-ios] Collecting artifacts from ${BUILD_SUBDIR}..."

    # Copy headers (LuaJIT + SDL3)
    find "${BUILD_SUBDIR}" -name "lua.h" -o -name "luajit.h" | while read -r h; do
        cp -R "$(dirname "$h")/"* "${DEPS_OUT}/include/" || true
    done
    find "${BUILD_SUBDIR}" -type d -name "SDL3" | while read -r d; do
        cp -R "$d" "${DEPS_OUT}/include/" || true
    done

    # Copy static archives (.a) and dynamic libraries (.dylib)
    find "${BUILD_SUBDIR}" -name "libluajit*.a" -exec cp -f {} "${DEPS_OUT}/lib/libluajit-5.1.a" \;
    find "${BUILD_SUBDIR}" -name "libSDL3*.a" -exec cp -f {} "${DEPS_OUT}/lib/" \;
    find "${BUILD_SUBDIR}" -name "libSDL3*.dylib" -exec cp -f {} "${DEPS_OUT}/frameworks/libSDL3.dylib" \;
    find "${BUILD_SUBDIR}" -name "libkoreader-monolibtic*.dylib" -exec cp -f {} "${DEPS_OUT}/frameworks/libkoreader-monolibtic.dylib" \;
popd >/dev/null

# Fix install names to @rpath for iOS Frameworks embedding
for dylib in "${DEPS_OUT}/frameworks/"*.dylib; do
    if [ -f "${dylib}" ]; then
        name="$(basename "${dylib}")"
        install_name_tool -id "@rpath/${name}" "${dylib}" || true
    fi
done

echo "[build-deps-ios] Collected iOS dependencies in ${DEPS_OUT}:"
ls -la "${DEPS_OUT}/lib" "${DEPS_OUT}/frameworks"
