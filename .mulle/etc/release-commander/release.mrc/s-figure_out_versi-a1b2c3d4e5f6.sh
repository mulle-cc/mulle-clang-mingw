#!/bin/bash
set -e

: "${MULLE_CLANG_SOURCE:?must be set}"
: "${MULLE_CLANG_BRANCH:?must be set}"
: "${MULLE_MINGW_UPSTREAM_TAG:?must be set}"
: "${MULLE_MINGW_UPSTREAM_URL:?must be set}"
: "${MULLE_MINGW_UPSTREAM_LLVM_VERSION:?must be set}"

BUNDLE="$(cd "$(dirname "$0")" && pwd)"
SOURCE="${MULLE_CLANG_SOURCE}"
BRANCH="${MULLE_CLANG_BRANCH}"

#
# MULLE_CLANG_SOURCE is either a local git directory or a remote URL.
# Local builds read straight from the checkout; remote builds fetch just
# enough of the branch to read the version file.
#
TMP=""
cleanup() { if [ -n "${TMP}" ]; then rm -rf "${TMP}"; fi; }
trap cleanup EXIT

case "${SOURCE}" in
*://*)
   SOURCE_KIND="remote"
   TMP="$(mktemp -d /tmp/mulle-clang-src.XXXXXX)"
   if ! git clone --quiet --depth 1 --no-checkout --filter=blob:none \
         --branch "${BRANCH}" "${SOURCE}" "${TMP}/src" 2> /dev/null; then
      git clone --quiet --depth 1 --no-checkout \
         --branch "${BRANCH}" "${SOURCE}" "${TMP}/src"
   fi
   SRC="${TMP}/src"
   ;;
*)
   SOURCE_KIND="local"
   SRC="${SOURCE}"
   ;;
esac

if ! git -C "${SRC}" rev-parse --verify --quiet "${BRANCH}" > /dev/null; then
   echo "branch ${BRANCH} not found in ${SOURCE}" >&2
   exit 1
fi
SOURCE_COMMIT="$(git -C "${SRC}" rev-parse "${BRANCH}^{commit}")"

VERSION="$(git -C "${SRC}" show "${BRANCH}:clang/bin/cmake-ninja.linux" \
   | grep -o 'VERSION:-[0-9][0-9.]*' | head -1 | sed 's/VERSION:-//')"
if [ -z "${VERSION}" ]; then
   echo "could not read VERSION from ${BRANCH} in ${SOURCE}" >&2
   exit 1
fi
if [ -n "${MULLE_CLANG_PROJECT_VERSION}" ] && \
   [ "${MULLE_CLANG_PROJECT_VERSION}" != "${VERSION}" ]; then
   echo "MULLE_CLANG_PROJECT_VERSION is ${MULLE_CLANG_PROJECT_VERSION}," \
        "but ${BRANCH} bakes VERSION=${VERSION}" >&2
   exit 1
fi
echo "compiler version: ${VERSION} (${BRANCH} @ ${SOURCE_COMMIT})"

LLVM_VERSION="${VERSION%.*}"
if [ "${LLVM_VERSION}" != "${MULLE_MINGW_UPSTREAM_LLVM_VERSION}" ]; then
   echo "compiler ${VERSION} is based on LLVM ${LLVM_VERSION}," \
        "but MULLE_MINGW_UPSTREAM_LLVM_VERSION is ${MULLE_MINGW_UPSTREAM_LLVM_VERSION}" >&2
   exit 1
fi
echo "llvm version: ${LLVM_VERSION}"

EXPECTED_BRANCH="mulle/${LLVM_VERSION}"
if [ "${BRANCH}" != "${EXPECTED_BRANCH}" ]; then
   echo "MULLE_CLANG_BRANCH is ${BRANCH}, expected ${EXPECTED_BRANCH}" >&2
   exit 1
fi

UPSTREAM_COMMIT="$(git ls-remote --tags "${MULLE_MINGW_UPSTREAM_URL}" \
   "refs/tags/${MULLE_MINGW_UPSTREAM_TAG}" | awk '{print $1}' | head -1)"
if [ -z "${UPSTREAM_COMMIT}" ]; then
   echo "upstream tag ${MULLE_MINGW_UPSTREAM_TAG} not found in ${MULLE_MINGW_UPSTREAM_URL}" >&2
   exit 1
fi
echo "upstream ${MULLE_MINGW_UPSTREAM_TAG}: ${UPSTREAM_COMMIT}"

printf 'VERSION=%q\nSOURCE_COMMIT=%q\nSOURCE_KIND=%q\n' \
   "${VERSION}" "${SOURCE_COMMIT}" "${SOURCE_KIND}" > "${BUNDLE}/.resolved.env"

echo "OK: mulle-clang ${VERSION} (${BRANCH}) from ${SOURCE_KIND} source," \
     "on upstream ${MULLE_MINGW_UPSTREAM_TAG} (LLVM ${LLVM_VERSION})"
