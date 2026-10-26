#!/bin/bash
set -e

: "${MULLE_MINGW_DIST_DIR:?must be set}"
: "${MULLE_CLANG_PROJECT_REPO:?must be set}"

BUNDLE="$(cd "$(dirname "$0")" && pwd)"
DIST="${MULLE_MINGW_DIST_DIR}"
REPO="${MULLE_CLANG_PROJECT_REPO}"

if [ -f "${BUNDLE}/.resolved.env" ]; then
   . "${BUNDLE}/.resolved.env"
fi
if [ -z "${VERSION}" ]; then
   echo "no resolved version (run the install task first)" >&2
   exit 1
fi

ASSET="mulle-clang-project-windows-${VERSION}.tgz"
ARTIFACT="${DIST}/${ASSET}"
CHECKSUM="${ARTIFACT}.sha256"

if [ ! -f "${ARTIFACT}" ]; then
   echo "missing ${ARTIFACT} (run the packaging task first)" >&2
   exit 1
fi
if [ ! -f "${CHECKSUM}" ]; then
   echo "missing ${CHECKSUM} (run the packaging task first)" >&2
   exit 1
fi

if ! gh release view "${VERSION}" --repo "${REPO}" > /dev/null 2>&1; then
   echo "release ${VERSION} does not exist on ${REPO}" >&2
   echo "tag and release the compiler first, then re-run this task" >&2
   exit 1
fi

gh release upload "${VERSION}" \
   --repo "${REPO}" \
   --clobber \
   "${ARTIFACT}" "${CHECKSUM}"

LOCAL_SIZE="$(stat -c %s "${ARTIFACT}")"
REMOTE_SIZE="$(gh release view "${VERSION}" --repo "${REPO}" --json assets \
   -q ".assets[] | select(.name == \"${ASSET}\") | .size")"

if [ -z "${REMOTE_SIZE}" ]; then
   echo "${ASSET} is not attached to release ${VERSION}" >&2
   exit 1
fi
if [ "${LOCAL_SIZE}" != "${REMOTE_SIZE}" ]; then
   echo "${ASSET} size mismatch: local ${LOCAL_SIZE}, remote ${REMOTE_SIZE}" >&2
   exit 1
fi
if ! gh release view "${VERSION}" --repo "${REPO}" --json assets \
      -q '.assets[].name' | grep -qxF "${ASSET}.sha256"; then
   echo "${ASSET}.sha256 is not attached to release ${VERSION}" >&2
   exit 1
fi

echo "OK: uploaded ${ASSET} (${REMOTE_SIZE} bytes) to ${REPO} release ${VERSION}"
