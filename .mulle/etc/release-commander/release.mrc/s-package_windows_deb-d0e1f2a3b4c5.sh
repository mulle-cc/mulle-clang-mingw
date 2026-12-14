#!/bin/bash
set -e

: "${MULLE_MINGW_REPO:?must be set}"
: "${MULLE_MINGW_PREFIX_BASE:?must be set}"
: "${MULLE_MINGW_DIST_DIR:?must be set}"

BUNDLE="$(cd "$(dirname "$0")" && pwd)"
REPO="${MULLE_MINGW_REPO}"
BASE="${MULLE_MINGW_PREFIX_BASE}"
OUT="${MULLE_MINGW_DIST_DIR}"

if [ -f "${BUNDLE}/.resolved.env" ]; then
   . "${BUNDLE}/.resolved.env"
fi
if [ -z "${VERSION}" ]; then
   echo "no resolved version (run the install task first)" >&2
   exit 1
fi
SRC="${BASE}/${VERSION}"

if [ ! -x "${SRC}/bin/x86_64-w64-mingw32-clang" ]; then
   echo "installed toolchain missing at ${SRC}" >&2
   exit 1
fi
if [ ! -L "${BASE}/latest" ] || [ "$(readlink "${BASE}/latest")" != "${VERSION}" ]; then
   echo "${BASE}/latest does not point to ${VERSION}" >&2
   exit 1
fi
if [ ! -x "${REPO}/package-deb" ]; then
   echo "missing ${REPO}/package-deb" >&2
   exit 1
fi

#
# The file name is derived by package-deb itself; compute the same name here
# so a naming drift fails loudly instead of leaving an unlisted artifact.
#
DEB_DIST="${DEB_DIST:-$( . /etc/os-release && echo "${VERSION_CODENAME}" )}"
DEB_ARCH="${DEB_ARCH:-$(dpkg --print-architecture)}"
DEB_ASSET="mulle-clang-project-windows-${VERSION}-${DEB_DIST}-${DEB_ARCH}.deb"
ARTIFACT="${OUT}/${DEB_ASSET}"

mkdir -p "${OUT}"
rm -f "${ARTIFACT}" "${ARTIFACT}.sha256" "${OUT}/.deb.env"

echo "packaging ${SRC} into ${ARTIFACT}"
DIST="${DEB_DIST}" ARCH="${DEB_ARCH}" OUTDIR="${OUT}" \
   "${REPO}/package-deb" "${VERSION}"

if [ ! -f "${ARTIFACT}" ]; then
   echo "package-deb did not produce ${ARTIFACT}" >&2
   ls -l "${OUT}" >&2
   exit 1
fi

( cd "${OUT}" && sha256sum "${DEB_ASSET}" > "${DEB_ASSET}.sha256" )

if ! dpkg-deb -f "${ARTIFACT}" Package Version > /dev/null 2>&1; then
   echo "${ARTIFACT} is not a readable Debian package" >&2
   exit 1
fi
#
# One listing, two checks. Piping into grep -q ends the pipe as soon as the
# name matches, and dpkg-deb then reports the resulting SIGPIPE as an error.
#
LISTING="$(mktemp)"
trap 'rm -f "${LISTING}"' EXIT
dpkg-deb -c "${ARTIFACT}" > "${LISTING}"

if ! grep -q "opt/mulle-clang-project-windows/${VERSION}/bin/clang-23$" \
      "${LISTING}"; then
   echo "${ARTIFACT} does not contain the compiler binary" >&2
   exit 1
fi
if ! grep -q "opt/mulle-clang-project-windows/latest -> ${VERSION}$" \
      "${LISTING}"; then
   echo "${ARTIFACT} does not link latest to ${VERSION}" >&2
   exit 1
fi

printf 'VERSION=%q\nDEB_ASSET=%q\nDEB_DIST=%q\nDEB_ARCH=%q\n' \
   "${VERSION}" "${DEB_ASSET}" "${DEB_DIST}" "${DEB_ARCH}" > "${OUT}/.deb.env"

ls -lh "${ARTIFACT}"
cat "${ARTIFACT}.sha256"
echo "OK: packaged ${ARTIFACT}"
