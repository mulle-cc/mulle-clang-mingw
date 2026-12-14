#!/bin/bash
set -e

: "${MULLE_MINGW_DIST_DIR:?must be set}"
: "${MULLE_CLANG_PROJECT_REPO:?must be set}"

BUNDLE="$(cd "$(dirname "$0")" && pwd)"
OUT="${MULLE_MINGW_DIST_DIR}"
REPO="${MULLE_CLANG_PROJECT_REPO}"

if [ -f "${BUNDLE}/.resolved.env" ]; then
   . "${BUNDLE}/.resolved.env"
fi
if [ -z "${VERSION}" ]; then
   echo "no resolved version (run the install task first)" >&2
   exit 1
fi

if [ ! -f "${OUT}/.deb.env" ]; then
   echo "missing ${OUT}/.deb.env (run the deb packaging task first)" >&2
   exit 1
fi
. "${OUT}/.deb.env"
if [ -z "${DEB_ASSET}" ]; then
   echo "${OUT}/.deb.env does not name the deb" >&2
   exit 1
fi

TGZ_ASSET="mulle-clang-project-windows-${VERSION}.tgz"
TGZ="${OUT}/${TGZ_ASSET}"
DEB="${OUT}/${DEB_ASSET}"

for i in "${TGZ}" "${TGZ}.sha256" "${DEB}" "${DEB}.sha256"; do
   if [ ! -f "${i}" ]; then
      echo "missing ${i} (run the packaging tasks first)" >&2
      exit 1
   fi
done

if ! gh release view "${VERSION}" --repo "${REPO}" > /dev/null 2>&1; then
   echo "release ${VERSION} does not exist on ${REPO}" >&2
   echo "tag and release the compiler first, then re-run this task" >&2
   exit 1
fi

gh release upload "${VERSION}" \
   --repo "${REPO}" \
   --clobber \
   "${TGZ}" "${TGZ}.sha256" "${DEB}" "${DEB}.sha256"

for pair in "${TGZ_ASSET}:${TGZ}" "${DEB_ASSET}:${DEB}"; do
   ASSET="${pair%%:*}"
   FILE="${pair#*:}"

   LOCAL_SIZE="$(stat -c %s "${FILE}")"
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
   echo "OK: ${ASSET} (${REMOTE_SIZE} bytes)"
done

echo "OK: uploaded tarball and deb to ${REPO} release ${VERSION}"
