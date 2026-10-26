#!/bin/bash
set -e

: "${MULLE_CLANG_BRANCH:?must be set}"
: "${MULLE_MINGW_REPO:?must be set}"

BUNDLE="$(cd "$(dirname "$0")" && pwd)"
REPO="${MULLE_MINGW_REPO}"
BRANCH="${MULLE_CLANG_BRANCH}"

if [ -f "${BUNDLE}/.resolved.env" ]; then
   . "${BUNDLE}/.resolved.env"
fi
if [ -z "${VERSION}" ]; then
   echo "no resolved version (run the install task first)" >&2
   exit 1
fi
MAJOR_MINOR="${VERSION%.*}"

cd "${REPO}"

CURRENT="$(git branch --show-current)"
if [ "${CURRENT}" != "${BRANCH}" ]; then
   echo "current branch is ${CURRENT}, expected ${BRANCH}" >&2
   exit 1
fi

sed -i "s|^: \${LLVM_VERSION:=.*|: \${LLVM_VERSION:=${BRANCH}}|" build-llvm.sh

sed -i "s|LLVM_VERSION=[0-9][0-9.]*|LLVM_VERSION=${BRANCH}|g" README.md
sed -i "s|mulle-clang-project-windows/[0-9][0-9.]*|mulle-clang-project-windows/${VERSION}|g" README.md
sed -i "s|ln -sfn [0-9][0-9.]* latest|ln -sfn ${VERSION} latest|g" README.md
sed -i "s|mulle-clang-[0-9][0-9.]*/mulle-clang-project|mulle-clang-${MAJOR_MINOR}/mulle-clang-project|g" README.md
sed -i "s|LLVM_VERSION=mulle/[0-9][0-9.]*|LLVM_VERSION=${BRANCH}|g" README.md

grep -q "LLVM_VERSION=${BRANCH}" README.md || {
   echo "README.md does not contain LLVM_VERSION=${BRANCH}" >&2
   exit 1
}
grep -q "mulle-clang-project-windows/${VERSION}" README.md || {
   echo "README.md does not contain the ${VERSION} install path" >&2
   exit 1
}
grep -q "^: \${LLVM_VERSION:=${BRANCH}}$" build-llvm.sh || {
   echo "build-llvm.sh does not default to ${BRANCH}" >&2
   exit 1
}

git add build-llvm.sh README.md
if git diff --cached --quiet; then
   echo "nothing to commit"
else
   git commit -m "new compiler version ${VERSION}"
fi

git push origin "${BRANCH}:${BRANCH}"

LOCAL="$(git rev-parse HEAD)"
REMOTE="$(git ls-remote --heads origin "${BRANCH}" | awk '{print $1}' | head -1)"
if [ "${LOCAL}" != "${REMOTE}" ]; then
   echo "remote ${BRANCH} is ${REMOTE}, local HEAD is ${LOCAL}" >&2
   exit 1
fi

echo "OK: pushed ${BRANCH} (${LOCAL}) and updated README.md for ${VERSION}"
