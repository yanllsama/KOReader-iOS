#!/usr/bin/env bash
# Extracts the platform-independent Lua frontend/fonts/plugins from a KOReader APK
# (either arm64 or arm v2026.07.1) and overlays our iOS Lua platform layer.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${ROOT_DIR}/build/koreader-bundle"
APK_PATH="${1:-}"

if [ -z "${APK_PATH}" ]; then
    # Auto-detect APK in parent directory (prefer arm64, fallback to arm)
    for candidate in \
        "${ROOT_DIR}/../koreader-android-arm64-"*.apk \
        "${ROOT_DIR}/../koreader-android-arm-"*.apk \
        "${ROOT_DIR}/"*.apk; do
        if [ -f "${candidate}" ]; then
            APK_PATH="${candidate}"
            break
        fi
    done
fi

if [ -z "${APK_PATH}" ] || [ ! -f "${APK_PATH}" ]; then
    echo "ERROR: No KOReader APK found. Pass path as first argument."
    echo "Usage: $0 /path/to/koreader-android-arm64-v2026.07.1.apk"
    exit 1
fi

echo "[extract-apk-assets] Using APK: ${APK_PATH}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

unzip -q -o "${APK_PATH}" "assets/module/koreader.7z" -d "${TMP_DIR}"

rm -rf "${OUT_DIR}"
mkdir -p "${OUT_DIR}"

if command -v 7z >/dev/null 2>&1; then
    7z x -y "${TMP_DIR}/assets/module/koreader.7z" -o"${OUT_DIR}" >/dev/null
elif command -v 7zz >/dev/null 2>&1; then
    7zz x -y "${TMP_DIR}/assets/module/koreader.7z" -o"${OUT_DIR}" >/dev/null
else
    tar -xf "${TMP_DIR}/assets/module/koreader.7z" -C "${OUT_DIR}"
fi

# Overlay iOS Lua runtime & device driver
echo "[extract-apk-assets] Overlaying ios/lua files..."
cp -R "${ROOT_DIR}/ios/lua/"* "${OUT_DIR}/"

# Patch frontend/device.lua to probe iOS right after Android
DEVICE_LUA="${OUT_DIR}/frontend/device.lua"
if ! grep -q 'device/ios/device' "${DEVICE_LUA}"; then
    python3 - "${DEVICE_LUA}" <<'PYEOF'
import sys
path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    src = f.read()

target = '    if isAndroid then\n        return require("device/android/device")\n    end'
replacement = target + '''

    local isIOS, _ = pcall(require, "ios")
    if isIOS then
        return require("device/ios/device")
    end'''

if target not in src:
    raise SystemExit("ERROR: Could not locate Android probe in frontend/device.lua")

src = src.replace(target, replacement, 1)
with open(path, "w", encoding="utf-8") as f:
    f.write(src)
print("[extract-apk-assets] Patched frontend/device.lua for iOS probe")
PYEOF
fi

# Patch ffi/loadlib.lua so iOS resolves libkoreader-monolibtic.dylib and libSDL3.dylib
# inside KOReader.app/Frameworks without calling `brew --prefix`.
LOADLIB_LUA="${OUT_DIR}/ffi/loadlib.lua"
if ! grep -q 'KO_IOS_FRAMEWORKS_DIR' "${LOADLIB_LUA}"; then
    python3 - "${LOADLIB_LUA}" <<'PYEOF'
import sys
path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    src = f.read()

old_line = '    path = (android and android.nativeLibraryDir or "libs") .. "/libkoreader-monolibtic." .. (ffi.os == "OSX" and "dylib" or "so"),'
new_line = '    path = (os.getenv("KO_IOS_FRAMEWORKS_DIR") or (android and android.nativeLibraryDir) or "libs") .. "/libkoreader-monolibtic." .. (ffi.os == "OSX" and "dylib" or "so"),'

if old_line not in src:
    raise SystemExit("ERROR: Could not locate monolibtic.path in ffi/loadlib.lua")

src = src.replace(old_line, new_line, 1)

old_osx = '    lib_search_path = "libs/?"'
new_osx = '    local ios_fw = os.getenv("KO_IOS_FRAMEWORKS_DIR")\n    lib_search_path = ios_fw and (ios_fw .. "/?;libs/?") or "libs/?"'
if old_osx in src:
    src = src.replace(old_osx, new_osx, 1)

with open(path, "w", encoding="utf-8") as f:
    f.write(src)
print("[extract-apk-assets] Patched ffi/loadlib.lua for iOS Frameworks directory")
PYEOF
fi

echo "[extract-apk-assets] Done -> ${OUT_DIR}"
