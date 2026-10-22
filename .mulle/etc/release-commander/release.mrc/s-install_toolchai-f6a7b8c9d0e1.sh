#!/bin/bash
set -e

: "${MULLE_CLANG_PROJECT_TAG:?must be set}"
: "${MULLE_MINGW_PREFIX_BASE:?must be set}"

TAG="${MULLE_CLANG_PROJECT_TAG}"
BASE="${MULLE_MINGW_PREFIX_BASE}"
BUILD="${BASE}/${TAG}.build"
FINAL="${BASE}/${TAG}"

if [ ! -f "${BUILD}/.smoke-ok" ]; then
   echo "no successful smoke test marker at ${BUILD}/.smoke-ok" >&2
   exit 1
fi

rm -f "${BUILD}/.build-ok" "${BUILD}/.smoke-ok"
rm -rf "${FINAL}"
mv "${BUILD}" "${FINAL}"
ln -sfn "${TAG}" "${BASE}/latest"

if [ "$(readlink "${BASE}/latest")" != "${TAG}" ]; then
   echo "latest does not point to ${TAG}" >&2
   exit 1
fi

"${BASE}/latest/bin/x86_64-w64-mingw32-clang" --version | head -1
echo "OK: installed ${FINAL} (latest -> ${TAG})"
