#!/bin/bash
set -e

: "${MULLE_CLANG_PROJECT_TAG:?must be set}"
: "${MULLE_MINGW_DIST_DIR:?must be set}"
: "${MULLE_CLANG_PROJECT_REPO:?must be set}"

TAG="${MULLE_CLANG_PROJECT_TAG}"
DIST="${MULLE_MINGW_DIST_DIR}"
REPO="${MULLE_CLANG_PROJECT_REPO}"
ASSET="mulle-clang-project-windows-${TAG}.tgz"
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

if ! gh release view "${TAG}" --repo "${REPO}" > /dev/null 2>&1; then
   echo "release ${TAG} does not exist, creating it for the existing tag"
   gh release create "${TAG}" \
      --repo "${REPO}" \
      --title "${TAG}" \
      --notes "mulle-clang ${TAG}" \
      --verify-tag
fi

gh release upload "${TAG}" \
   --repo "${REPO}" \
   --clobber \
   "${ARTIFACT}" "${CHECKSUM}"

LOCAL_SIZE="$(stat -c %s "${ARTIFACT}")"
REMOTE_SIZE="$(gh release view "${TAG}" --repo "${REPO}" --json assets \
   -q ".assets[] | select(.name == \"${ASSET}\") | .size")"

if [ -z "${REMOTE_SIZE}" ]; then
   echo "${ASSET} is not attached to release ${TAG}" >&2
   exit 1
fi
if [ "${LOCAL_SIZE}" != "${REMOTE_SIZE}" ]; then
   echo "${ASSET} size mismatch: local ${LOCAL_SIZE}, remote ${REMOTE_SIZE}" >&2
   exit 1
fi
if ! gh release view "${TAG}" --repo "${REPO}" --json assets \
      -q '.assets[].name' | grep -qxF "${ASSET}.sha256"; then
   echo "${ASSET}.sha256 is not attached to release ${TAG}" >&2
   exit 1
fi

echo "OK: uploaded ${ASSET} (${REMOTE_SIZE} bytes) to ${REPO} release ${TAG}"
