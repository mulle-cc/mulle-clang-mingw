#!/bin/bash
set -e

: "${MULLE_CLANG_PROJECT_TAG:?must be set}"
: "${MULLE_CLANG_BRANCH:?must be set}"
: "${MULLE_MINGW_REPO:?must be set}"
: "${MULLE_CLANG_PROJECT_DIR:?must be set}"
: "${MULLE_MINGW_PREFIX_BASE:?must be set}"
: "${MULLE_MINGW_ARCHS:?must be set}"

REPO="${MULLE_MINGW_REPO}"
TAG="${MULLE_CLANG_PROJECT_TAG}"
BRANCH="${MULLE_CLANG_BRANCH}"

cd "${REPO}"

CURRENT="$(git branch --show-current)"
if [ "${CURRENT}" != "${BRANCH}" ]; then
   echo "current branch is ${CURRENT}, expected ${BRANCH}" >&2
   exit 1
fi

DIRTY="$(git status --porcelain --untracked-files=no)"
if [ -n "${DIRTY}" ]; then
   echo "work tree not clean in ${REPO}:" >&2
   echo "${DIRTY}" >&2
   exit 1
fi

# build-llvm.sh reuses an existing llvm-project/ without checking out
# LLVM_VERSION again. Remove stale downloads so the requested tag is used.
rm -rf llvm-project mingw-w64 lldb-mi libffi cpython* python-native toolchain

PREFIX="${MULLE_MINGW_PREFIX_BASE}/${TAG}.build"
rm -rf "${PREFIX}"
mkdir -p "${MULLE_MINGW_PREFIX_BASE}"

echo "building ${TAG} for ${MULLE_MINGW_ARCHS} into ${PREFIX}"

CC=clang \
CXX=clang++ \
LLVM_REPOSITORY="${MULLE_CLANG_PROJECT_DIR}" \
LLVM_VERSION="${TAG}" \
LLVM_BUILD_TYPE=Release \
TOOLCHAIN_ARCHS="${MULLE_MINGW_ARCHS}" \
   ./build-all.sh "${PREFIX}"

if [ ! -x "${PREFIX}/bin/x86_64-w64-mingw32-clang" ]; then
   echo "build finished but ${PREFIX}/bin/x86_64-w64-mingw32-clang is missing" >&2
   exit 1
fi

touch "${PREFIX}/.build-ok"
echo "OK: built ${PREFIX}"
