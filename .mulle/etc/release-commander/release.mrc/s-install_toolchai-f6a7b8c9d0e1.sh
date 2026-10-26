#!/bin/bash
set -e

: "${MULLE_MINGW_REPO:?must be set}"
: "${MULLE_MINGW_PREFIX_BASE:?must be set}"

BUNDLE="$(cd "$(dirname "$0")" && pwd)"
REPO="${MULLE_MINGW_REPO}"
BASE="${MULLE_MINGW_PREFIX_BASE}"
BUILD="${BASE}/.build"

if [ -f "${BUNDLE}/.resolved.env" ]; then
   . "${BUNDLE}/.resolved.env"
fi

if [ ! -f "${BUILD}/.smoke-ok" ]; then
   echo "no successful smoke test marker at ${BUILD}/.smoke-ok" >&2
   exit 1
fi

#
# The built source is authoritative for the version, regardless of whether
# it came from a local directory or a remote URL.
#
BUILT_VERSION="$(grep -o 'VERSION:-[0-9][0-9.]*' \
   "${REPO}/llvm-project/clang/bin/cmake-ninja.linux" | head -1 | sed 's/VERSION:-//')"
if [ -z "${BUILT_VERSION}" ]; then
   echo "could not read VERSION from the built llvm-project" >&2
   exit 1
fi
if [ -n "${VERSION}" ] && [ "${BUILT_VERSION}" != "${VERSION}" ]; then
   echo "built ${BUILT_VERSION}, but version resolution expected ${VERSION}" >&2
   exit 1
fi
if [ -n "${MULLE_CLANG_PROJECT_VERSION}" ] && \
   [ "${MULLE_CLANG_PROJECT_VERSION}" != "${BUILT_VERSION}" ]; then
   echo "MULLE_CLANG_PROJECT_VERSION is ${MULLE_CLANG_PROJECT_VERSION}," \
        "but the build is ${BUILT_VERSION}" >&2
   exit 1
fi
VERSION="${BUILT_VERSION}"
FINAL="${BASE}/${VERSION}"

rm -f "${BUILD}/.build-ok" "${BUILD}/.smoke-ok"
rm -rf "${FINAL}"
mv "${BUILD}" "${FINAL}"
ln -sfn "${VERSION}" "${BASE}/latest"

if [ "$(readlink "${BASE}/latest")" != "${VERSION}" ]; then
   echo "latest does not point to ${VERSION}" >&2
   exit 1
fi

printf 'VERSION=%q\nSOURCE_COMMIT=%q\nSOURCE_KIND=%q\n' \
   "${VERSION}" "${SOURCE_COMMIT}" "${SOURCE_KIND}" > "${BUNDLE}/.resolved.env"

"${BASE}/latest/bin/x86_64-w64-mingw32-clang" --version | head -1
echo "OK: installed ${FINAL} (latest -> ${VERSION})"
