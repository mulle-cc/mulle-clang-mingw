#!/bin/bash
set -e

# Dispatch stage 1 (mulle-release.yml): builds the cross toolchain on a clean
# Namespace runner, packages the tarball and the deb, and uploads all four files
# to the compiler release. This is tasks 4-10 of this bundle done remotely.

: "${MULLE_MINGW_GITHUB_REPO:?must be set}"
: "${MULLE_CLANG_PROJECT_REPO:?must be set}"

BUNDLE="$(cd "$(dirname "$0")" && pwd)"
if [ -f "${BUNDLE}/.resolved.env" ]; then
   . "${BUNDLE}/.resolved.env"
fi
if [ -z "${VERSION}" ]; then
   echo "no resolved version (run the install task first)" >&2
   exit 1
fi

TAG="${MULLE_CLANG_PROJECT_TAG:-${VERSION}}"
BRANCH="${MULLE_CLANG_BRANCH:-mulle/23.1.7}"
RUNNER="${MULLE_MINGW_RUNNER:-nscloud-ubuntu-22.04-amd64-16x32}"
UPLOAD="${MULLE_MINGW_UPLOAD:-true}"
WORKFLOW="mulle-release.yml"

echo "stage 1: ${WORKFLOW} on ${MULLE_MINGW_GITHUB_REPO}"
echo "  tag=${TAG} branch=${BRANCH} runner=${RUNNER} upload=${UPLOAD}"

# The workflow itself fails fast on a missing release, but only after the
# dispatch has cost a runner slot, so check here first.
if ! gh release view "${TAG}" --repo "${MULLE_CLANG_PROJECT_REPO}" > /dev/null 2>&1; then
   echo "release ${TAG} does not exist on ${MULLE_CLANG_PROJECT_REPO}" >&2
   echo "create it first, then re-run this task:" >&2
   echo "  gh release create ${TAG} --repo ${MULLE_CLANG_PROJECT_REPO} --title 'mulle-clang ${TAG}' --notes '...'" >&2
   exit 1
fi

# This secret is the only thing that can write to the other repository, and its
# value cannot be read back, so presence is all that is checkable here. The run
# below proves the rest.
if ! gh secret list --repo "${MULLE_MINGW_GITHUB_REPO}" | cut -f1 \
      | grep -qxF "MULLE_CLANG_PROJECT_TOKEN"; then
   echo "MULLE_CLANG_PROJECT_TOKEN is not set on ${MULLE_MINGW_GITHUB_REPO}" >&2
   echo "mint a classic PAT with only the public_repo scope, then:" >&2
   echo "  gh secret set MULLE_CLANG_PROJECT_TOKEN --repo ${MULLE_MINGW_GITHUB_REPO}" >&2
   echo "do not delete it before the stage 2 task has uploaded" >&2
   exit 1
fi

# gh workflow run does not report the run it created, so remember the newest
# existing run and wait for a different one to appear.
PREVIOUS="$(gh run list --repo "${MULLE_MINGW_GITHUB_REPO}" --workflow "${WORKFLOW}" \
   --limit 1 --json databaseId -q '.[0].databaseId // ""')"

gh workflow run "${WORKFLOW}" --repo "${MULLE_MINGW_GITHUB_REPO}" \
   -f tag="${TAG}" \
   -f compiler_branch="${BRANCH}" \
   -f runner="${RUNNER}" \
   -f upload="${UPLOAD}"

RUN_ID=""
for _ in $(seq 1 60); do
   RUN_ID="$(gh run list --repo "${MULLE_MINGW_GITHUB_REPO}" --workflow "${WORKFLOW}" \
      --limit 1 --json databaseId -q '.[0].databaseId // ""')"
   if [ -n "${RUN_ID}" ] && [ "${RUN_ID}" != "${PREVIOUS}" ]; then
      break
   fi
   RUN_ID=""
   sleep 5
done
if [ -z "${RUN_ID}" ]; then
   echo "no run appeared for ${WORKFLOW} within five minutes" >&2
   echo "check: gh run list --repo ${MULLE_MINGW_GITHUB_REPO} --workflow ${WORKFLOW}" >&2
   exit 1
fi

# --exit-status turns a failed or timed-out run into a non-zero exit here.
# Queued is the normal state for a mistyped runner label, which never fails.
echo "watching run ${RUN_ID}"
gh run watch "${RUN_ID}" --repo "${MULLE_MINGW_GITHUB_REPO}" --exit-status

echo "OK: stage 1 uploaded to ${MULLE_CLANG_PROJECT_REPO} release ${TAG}"
echo "    https://github.com/${MULLE_MINGW_GITHUB_REPO}/actions/runs/${RUN_ID}"
