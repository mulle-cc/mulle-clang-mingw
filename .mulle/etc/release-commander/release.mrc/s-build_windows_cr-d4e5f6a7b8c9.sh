#!/bin/bash
set -e

: "${MULLE_CLANG_SOURCE:?must be set}"
: "${MULLE_CLANG_BRANCH:?must be set}"
: "${MULLE_MINGW_REPO:?must be set}"
: "${MULLE_MINGW_PREFIX_BASE:?must be set}"
: "${MULLE_MINGW_ARCHS:?must be set}"

BUNDLE="$(cd "$(dirname "$0")" && pwd)"
REPO="${MULLE_MINGW_REPO}"
SOURCE="${MULLE_CLANG_SOURCE}"
BRANCH="${MULLE_CLANG_BRANCH}"

if [ -f "${BUNDLE}/.resolved.env" ]; then
   . "${BUNDLE}/.resolved.env"
fi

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
# LLVM_VERSION again. Remove stale downloads so the requested branch is used.
rm -rf llvm-project mingw-w64 lldb-mi libffi cpython* python-native toolchain

PREFIX="${MULLE_MINGW_PREFIX_BASE}/.build"
rm -rf "${PREFIX}"
mkdir -p "${MULLE_MINGW_PREFIX_BASE}"

echo "building ${BRANCH} from ${SOURCE} for ${MULLE_MINGW_ARCHS} into ${PREFIX}"

CC=clang \
CXX=clang++ \
LLVM_REPOSITORY="${SOURCE}" \
LLVM_VERSION="${BRANCH}" \
LLVM_BUILD_TYPE=Release \
TOOLCHAIN_ARCHS="${MULLE_MINGW_ARCHS}" \
   ./build-all.sh "${PREFIX}"

if [ ! -x "${PREFIX}/bin/x86_64-w64-mingw32-clang" ]; then
   echo "build finished but ${PREFIX}/bin/x86_64-w64-mingw32-clang is missing" >&2
   exit 1
fi

#
# The version comes from the source that was actually built, so local and
# remote builds behave the same. It also proves the branch did not move
# between version resolution and the build.
#
BUILT_VERSION="$(grep -o 'VERSION:-[0-9][0-9.]*' \
   llvm-project/clang/bin/cmake-ninja.linux | head -1 | sed 's/VERSION:-//')"
BUILT_COMMIT="$(git -C llvm-project rev-parse HEAD)"

if [ -z "${BUILT_VERSION}" ]; then
   echo "could not read VERSION from the built llvm-project" >&2
   exit 1
fi
if [ -n "${VERSION}" ] && [ "${BUILT_VERSION}" != "${VERSION}" ]; then
   echo "built ${BUILT_VERSION}, but version resolution expected ${VERSION}" >&2
   exit 1
fi
if [ -n "${SOURCE_COMMIT}" ] && [ "${BUILT_COMMIT}" != "${SOURCE_COMMIT}" ]; then
   echo "built ${BRANCH} at ${BUILT_COMMIT}, but resolution saw ${SOURCE_COMMIT}" >&2
   echo "the branch moved during the build, re-run from the first task" >&2
   exit 1
fi

echo "built version: ${BUILT_VERSION} (${BRANCH} @ ${BUILT_COMMIT})"
touch "${PREFIX}/.build-ok"
echo "OK: built ${PREFIX}"
