#!/bin/bash
set -e

: "${MULLE_CLANG_PROJECT_TAG:?must be set}"
: "${MULLE_CLANG_BRANCH:?must be set}"
: "${MULLE_MINGW_REPO:?must be set}"

REPO="${MULLE_MINGW_REPO}"
TAG="${MULLE_CLANG_PROJECT_TAG}"
BRANCH="${MULLE_CLANG_BRANCH}"
MAJOR_MINOR="${TAG%.*}"

cd "${REPO}"

CURRENT="$(git branch --show-current)"
if [ "${CURRENT}" != "${BRANCH}" ]; then
   echo "current branch is ${CURRENT}, expected ${BRANCH}" >&2
   exit 1
fi

sed -i "s|^: \${LLVM_VERSION:=.*|: \${LLVM_VERSION:=${TAG}}|" build-llvm.sh

sed -i "s/LLVM_VERSION=[0-9][0-9.]*/LLVM_VERSION=${TAG}/g" README.md
sed -i "s|mulle-clang-project-windows/[0-9][0-9.]*|mulle-clang-project-windows/${TAG}|g" README.md
sed -i "s|ln -sfn [0-9][0-9.]* latest|ln -sfn ${TAG} latest|g" README.md
sed -i "s|mulle-clang-[0-9][0-9.]*/mulle-clang-project|mulle-clang-${MAJOR_MINOR}/mulle-clang-project|g" README.md
sed -i "s|LLVM_VERSION=mulle/[0-9][0-9.]*|LLVM_VERSION=${BRANCH}|g" README.md

grep -q "LLVM_VERSION=${TAG}" README.md || {
   echo "README.md does not contain LLVM_VERSION=${TAG}" >&2
   exit 1
}
grep -q "mulle-clang-project-windows/${TAG}" README.md || {
   echo "README.md does not contain the ${TAG} install path" >&2
   exit 1
}
grep -q "^: \${LLVM_VERSION:=${TAG}}$" build-llvm.sh || {
   echo "build-llvm.sh does not default to ${TAG}" >&2
   exit 1
}

git add build-llvm.sh README.md
if git diff --cached --quiet; then
   echo "nothing to commit"
else
   git commit -m "new compiler version ${TAG}"
fi

git push origin "${BRANCH}:${BRANCH}"

LOCAL="$(git rev-parse HEAD)"
REMOTE="$(git ls-remote --heads origin "${BRANCH}" | awk '{print $1}' | head -1)"
if [ "${LOCAL}" != "${REMOTE}" ]; then
   echo "remote ${BRANCH} is ${REMOTE}, local HEAD is ${LOCAL}" >&2
   exit 1
fi

echo "OK: pushed ${BRANCH} (${LOCAL}) and updated README.md for ${TAG}"
