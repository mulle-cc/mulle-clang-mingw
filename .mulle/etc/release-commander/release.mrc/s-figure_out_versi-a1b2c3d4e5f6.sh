#!/bin/bash
set -e

: "${MULLE_CLANG_PROJECT_TAG:?must be set}"
: "${MULLE_CLANG_BRANCH:?must be set}"
: "${MULLE_CLANG_PROJECT_DIR:?must be set}"
: "${MULLE_MINGW_UPSTREAM_TAG:?must be set}"
: "${MULLE_MINGW_UPSTREAM_URL:?must be set}"
: "${MULLE_MINGW_UPSTREAM_LLVM_VERSION:?must be set}"

DIR="${MULLE_CLANG_PROJECT_DIR}"
TAG="${MULLE_CLANG_PROJECT_TAG}"

cd "${DIR}"

if ! git rev-parse --verify --quiet "refs/tags/${TAG}" > /dev/null; then
   echo "tag ${TAG} not found locally in ${DIR}" >&2
   echo "fetch tags first: git -C $(printf '%q' "${DIR}") fetch --tags origin" >&2
   exit 1
fi

VERSION="$(git show "${TAG}:clang/bin/cmake-ninja.linux" \
   | grep -o 'VERSION:-[0-9][0-9.]*' | head -1 | sed 's/VERSION:-//')"
if [ "${VERSION}" != "${TAG}" ]; then
   echo "compiler tag ${TAG} bakes VERSION=${VERSION} (expected ${TAG})" >&2
   exit 1
fi
echo "compiler version: ${VERSION}"

LLVM_VERSION="${VERSION%.*}"
if [ "${LLVM_VERSION}" != "${MULLE_MINGW_UPSTREAM_LLVM_VERSION}" ]; then
   echo "compiler ${VERSION} is based on LLVM ${LLVM_VERSION}," \
        "but MULLE_MINGW_UPSTREAM_LLVM_VERSION is ${MULLE_MINGW_UPSTREAM_LLVM_VERSION}" >&2
   exit 1
fi
echo "llvm version: ${LLVM_VERSION}"

EXPECTED_BRANCH="mulle/${LLVM_VERSION}"
if [ "${MULLE_CLANG_BRANCH}" != "${EXPECTED_BRANCH}" ]; then
   echo "MULLE_CLANG_BRANCH is ${MULLE_CLANG_BRANCH}, expected ${EXPECTED_BRANCH}" >&2
   exit 1
fi

UPSTREAM_COMMIT="$(git ls-remote --tags "${MULLE_MINGW_UPSTREAM_URL}" \
   "refs/tags/${MULLE_MINGW_UPSTREAM_TAG}" | awk '{print $1}' | head -1)"
if [ -z "${UPSTREAM_COMMIT}" ]; then
   echo "upstream tag ${MULLE_MINGW_UPSTREAM_TAG} not found in ${MULLE_MINGW_UPSTREAM_URL}" >&2
   exit 1
fi
echo "upstream ${MULLE_MINGW_UPSTREAM_TAG}: ${UPSTREAM_COMMIT}"

echo "OK: mulle-clang ${TAG} (${MULLE_CLANG_BRANCH}) on upstream" \
     "${MULLE_MINGW_UPSTREAM_TAG} (LLVM ${LLVM_VERSION})"
