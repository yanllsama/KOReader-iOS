#!/usr/bin/env bash
# Packages a built Release-iphoneos/KOReader.app bundle into an unsigned .ipa
# ready for sideloading with AltStore, SideStore, or Sideloadly.
set -euo pipefail

APP_PATH="${1:-}"
OUT_IPA="${2:-KOReader-iOS-v2026.07.1.ipa}"

if [ -z "${APP_PATH}" ] || [ ! -d "${APP_PATH}" ]; then
    echo "ERROR: .app bundle not found: ${APP_PATH}"
    echo "Usage: $0 /path/to/KOReader.app [output.ipa]"
    exit 1
fi

STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "${STAGE_DIR}"' EXIT

mkdir -p "${STAGE_DIR}/Payload"
cp -R "${APP_PATH}" "${STAGE_DIR}/Payload/"

# Strip any extended attributes or stray code signatures that break AltStore re-signing
rm -rf "${STAGE_DIR}/Payload/"*.app/_CodeSignature

ABS_OUT="$(cd "$(dirname "${OUT_IPA}")" && pwd)/$(basename "${OUT_IPA}")"
rm -f "${ABS_OUT}"

pushd "${STAGE_DIR}" >/dev/null
    zip -qry "${ABS_OUT}" Payload
popd >/dev/null

echo "[package-ipa] Created IPA: ${ABS_OUT} ($(du -h "${ABS_OUT}" | cut -f1))"
