#!/bin/bash
set -e

: "${MULLE_CLANG_PROJECT_TAG:?must be set}"
: "${MULLE_CLANG_BRANCH:?must be set}"
: "${MULLE_MINGW_REPO:?must be set}"
: "${MULLE_MINGW_PREVIOUS_BRANCH:?must be set}"
: "${MULLE_MINGW_UPSTREAM_TAG:?must be set}"
: "${MULLE_MINGW_UPSTREAM_URL:?must be set}"
: "${MULLE_MINGW_UPSTREAM_LLVM_VERSION:?must be set}"

REPO="${MULLE_MINGW_REPO}"
BRANCH="${MULLE_CLANG_BRANCH}"
TAG="${MULLE_CLANG_PROJECT_TAG}"
UPSTREAM_TAG="${MULLE_MINGW_UPSTREAM_TAG}"

cd "${REPO}"

DIRTY="$(git status --porcelain --untracked-files=no)"
if [ -n "${DIRTY}" ]; then
   echo "work tree not clean in ${REPO}:" >&2
   echo "${DIRTY}" >&2
   exit 1
fi

if ! git remote get-url upstream > /dev/null 2>&1; then
   git remote add upstream "${MULLE_MINGW_UPSTREAM_URL}"
fi
git fetch upstream --tags --prune

if git show-ref --verify --quiet "refs/heads/${BRANCH}"; then
   git checkout "${BRANCH}"
else
   if ! git show-ref --verify --quiet "refs/heads/${MULLE_MINGW_PREVIOUS_BRANCH}"; then
      echo "previous branch ${MULLE_MINGW_PREVIOUS_BRANCH} not found" >&2
      exit 1
   fi
   echo "creating ${BRANCH} from ${MULLE_MINGW_PREVIOUS_BRANCH}"
   git checkout -b "${BRANCH}" "${MULLE_MINGW_PREVIOUS_BRANCH}"
fi

if git merge-base --is-ancestor "${UPSTREAM_TAG}" HEAD; then
   echo "upstream ${UPSTREAM_TAG} already merged into ${BRANCH}"
else
   echo "merging upstream ${UPSTREAM_TAG} into ${BRANCH}"
   git merge --no-commit --no-ff "${UPSTREAM_TAG}" || true

   for f in $(git diff --name-only --diff-filter=U); do
      case "${f}" in
      build-llvm.sh)
         echo "resolving ${f}: keeping mulle defaults"
         git checkout --ours "${f}"
         git add "${f}"
         ;;
      *)
         echo "unresolved merge conflict in ${f}" >&2
         git merge --abort
         exit 1
         ;;
      esac
   done

   if [ ! -f .git/MERGE_HEAD ]; then
      echo "merge of ${UPSTREAM_TAG} did not produce a merge state" >&2
      exit 1
   fi
fi

#
# build-llvm.sh must build OUR compiler, never stock LLVM.
#
sed -i 's|^: ${LLVM_REPOSITORY:=.*|: ${LLVM_REPOSITORY:=https://github.com/mulle-cc/mulle-clang-project.git}|' build-llvm.sh
sed -i "s|^: \${LLVM_VERSION:=.*|: \${LLVM_VERSION:=${TAG}}|" build-llvm.sh

if ! grep -q '^: ${LLVM_BUILD_TYPE:=Release}$' build-llvm.sh; then
   sed -i "/^: \${LLVM_VERSION:=/a : \${LLVM_BUILD_TYPE:=Release}" build-llvm.sh
fi

if ! grep -q '^: ${LLVM_REPOSITORY:=https://github.com/mulle-cc/mulle-clang-project.git}$' build-llvm.sh; then
   echo "LLVM_REPOSITORY is not the mulle repository" >&2
   exit 1
fi
if ! grep -q "^: \${LLVM_VERSION:=${TAG}}$" build-llvm.sh; then
   echo "LLVM_VERSION is not ${TAG}" >&2
   exit 1
fi
if grep -q '^: ${LLVM_VERSION:=llvmorg-' build-llvm.sh; then
   echo "upstream llvmorg-* pin leaked into build-llvm.sh" >&2
   exit 1
fi

git add build-llvm.sh

if git grep -q -E '^(<<<<<<< |>>>>>>> )' -- . 2> /dev/null; then
   echo "conflict markers remain in the work tree" >&2
   exit 1
fi

if [ -f .git/MERGE_HEAD ]; then
   git commit -m "Merge upstream llvm-mingw ${UPSTREAM_TAG} (LLVM ${MULLE_MINGW_UPSTREAM_LLVM_VERSION}) into ${BRANCH}"
elif ! git diff --cached --quiet; then
   git commit -m "new compiler version ${TAG}"
else
   echo "nothing to commit, ${BRANCH} is up to date"
fi

git log --oneline -3
echo "OK: ${BRANCH} contains upstream ${UPSTREAM_TAG}"
