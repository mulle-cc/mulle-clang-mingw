#!/bin/bash
set -e

: "${MULLE_CLANG_PROJECT_TAG:?must be set}"
: "${MULLE_MINGW_PREFIX_BASE:?must be set}"
: "${MULLE_MINGW_DIST_DIR:?must be set}"

TAG="${MULLE_CLANG_PROJECT_TAG}"
BASE="${MULLE_MINGW_PREFIX_BASE}"
DIST="${MULLE_MINGW_DIST_DIR}"
SRC="${BASE}/${TAG}"

if [ ! -x "${SRC}/bin/x86_64-w64-mingw32-clang" ]; then
   echo "installed toolchain missing at ${SRC}" >&2
   exit 1
fi
if [ ! -L "${BASE}/latest" ] || [ "$(readlink "${BASE}/latest")" != "${TAG}" ]; then
   echo "${BASE}/latest does not point to ${TAG}" >&2
   exit 1
fi

mkdir -p "${DIST}"
ARTIFACT="${DIST}/mulle-clang-project-windows-${TAG}.tgz"
rm -f "${ARTIFACT}" "${ARTIFACT}.sha256"

echo "packaging ${SRC} into ${ARTIFACT}"
tar -C / \
    --owner=0 --group=0 --numeric-owner --sort=name \
    ${SOURCE_DATE_EPOCH:+--mtime=@${SOURCE_DATE_EPOCH}} \
    -czf "${ARTIFACT}" "opt/mulle-clang-project-windows/${TAG}"

( cd "${DIST}" && sha256sum "$(basename "${ARTIFACT}")" > "$(basename "${ARTIFACT}").sha256" )

if ! tar tzf "${ARTIFACT}" \
      | grep -qx "opt/mulle-clang-project-windows/${TAG}/bin/x86_64-w64-mingw32-clang"; then
   echo "archive does not contain the expected compiler binary" >&2
   exit 1
fi

ls -lh "${ARTIFACT}"
cat "${ARTIFACT}.sha256"
echo "OK: packaged ${ARTIFACT}"
