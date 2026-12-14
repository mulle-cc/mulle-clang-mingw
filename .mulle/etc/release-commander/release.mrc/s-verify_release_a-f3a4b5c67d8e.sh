#!/bin/bash
set -e

# Check that a release carries the whole Windows set with matching checksums,
# then retire the CI token. Both assertions are cheap: the .sha256 files are a
# few bytes and the asset digests come from the API, so the 883 MB installer is
# never downloaded here.

: "${MULLE_MINGW_GITHUB_REPO:?must be set}"
: "${MULLE_CLANG_PROJECT_REPO:?must be set}"
: "${MULLE_MINGW_DIST_DIR:?must be set}"

BUNDLE="$(cd "$(dirname "$0")" && pwd)"
if [ -f "${BUNDLE}/.resolved.env" ]; then
   . "${BUNDLE}/.resolved.env"
fi
if [ -z "${VERSION}" ]; then
   echo "no resolved version (run the install task first)" >&2
   exit 1
fi

TAG="${MULLE_CLANG_PROJECT_TAG:-${VERSION}}"
KEEP="${MULLE_MINGW_KEEP_TOKEN:-0}"

# The deb's name is computed from the build host, so take it from the packaging
# task's record instead of reconstructing the distro suffix.
DEB_ASSET=""
if [ -f "${MULLE_MINGW_DIST_DIR}/.deb.env" ]; then
   . "${MULLE_MINGW_DIST_DIR}/.deb.env"
fi
if [ -z "${DEB_ASSET}" ]; then
   OEMBED="$(gh release view "${TAG}" --repo "${MULLE_CLANG_PROJECT_REPO}" --json assets \
      -q '[.assets[].name | select(endswith(".deb"))][0] // ""')"
   if [ -z "${OEMBED}" ]; then
      echo "release ${TAG} carries no .deb (run the stage 1 task first)" >&2
      exit 1
   fi
   DEB_ASSET="${OEMBED}"
fi

TGZ_ASSET="mulle-clang-project-windows-${VERSION}.tgz"
EXE_ASSET="mulle-clang-${VERSION}-windows-x64.exe"

echo "verifying ${MULLE_CLANG_PROJECT_REPO} release ${TAG}"
for asset in "${TGZ_ASSET}" "${DEB_ASSET}" "${EXE_ASSET}"; do
   if ! gh release view "${TAG}" --repo "${MULLE_CLANG_PROJECT_REPO}" --json assets \
         -q '.assets[].name' | grep -qxF "${asset}"; then
      echo "missing ${asset} on release ${TAG}" >&2
      exit 1
   fi
done

TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT
gh release download "${TAG}" --repo "${MULLE_CLANG_PROJECT_REPO}" \
   --pattern '*.sha256' --dir "${TMP}" > /dev/null

for asset in "${TGZ_ASSET}" "${DEB_ASSET}" "${EXE_ASSET}"; do
   SUMFILE="${TMP}/${asset}.sha256"
   if [ ! -f "${SUMFILE}" ]; then
      echo "missing ${asset}.sha256 on release ${TAG}" >&2
      exit 1
   fi
   WANT="$(awk 'NR == 1 { print $1 }' "${SUMFILE}")"
   if [ -z "${WANT}" ]; then
      echo "${asset}.sha256 is empty" >&2
      exit 1
   fi

   HAVE="$(gh release view "${TAG}" --repo "${MULLE_CLANG_PROJECT_REPO}" --json assets \
      -q ".assets[] | select(.name == \"${asset}\") | .digest // \"-\"")"
   if [ "${HAVE}" = "-" ] || [ -z "${HAVE}" ]; then
      echo "note: no server-side digest for ${asset}; ${asset}.sha256 says ${WANT}"
      continue
   fi
   if [ "${HAVE}" != "sha256:${WANT}" ]; then
      echo "${asset}: release digest ${HAVE} disagrees with ${asset}.sha256 (sha256:${WANT})" >&2
      exit 1
   fi
   echo "OK: ${asset} sha256 ${WANT}"
done

if [ "${KEEP}" = "1" ]; then
   echo "kept MULLE_CLANG_PROJECT_TOKEN on ${MULLE_MINGW_GITHUB_REPO} (MULLE_MINGW_KEEP_TOKEN=1)"
else
   gh secret delete MULLE_CLANG_PROJECT_TOKEN --repo "${MULLE_MINGW_GITHUB_REPO}"
   echo "deleted MULLE_CLANG_PROJECT_TOKEN from ${MULLE_MINGW_GITHUB_REPO}"
fi

echo "OK: release ${TAG} carries the tarball, the deb and the installer"
