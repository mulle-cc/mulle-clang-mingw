#!/bin/bash
set -e

# Dispatch stage 2 (mulle-windows-host.yml): downloads the stage-1 deb back from
# the release, installs it, cross-builds the compiler that runs ON Windows, and
# wraps it in the Inno Setup installer. Uses the same secret as stage 1.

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
WORKFLOW="mulle-windows-host.yml"

echo "stage 2: ${WORKFLOW} on ${MULLE_MINGW_GITHUB_REPO}"
echo "  tag=${TAG} branch=${BRANCH} runner=${RUNNER} upload=${UPLOAD}"

if ! gh release view "${TAG}" --repo "${MULLE_CLANG_PROJECT_REPO}" > /dev/null 2>&1; then
   echo "release ${TAG} does not exist on ${MULLE_CLANG_PROJECT_REPO}" >&2
   exit 1
fi

# Stage 2 has nothing to build from without the deb stage 1 uploaded; the job
# would fail at its install step after a dispatch and a checkout.
DEBS="$(gh release view "${TAG}" --repo "${MULLE_CLANG_PROJECT_REPO}" --json assets \
   -q '[.assets[].name | select(endswith(".deb"))] | length')"
if [ "${DEBS:-0}" -eq 0 ]; then
   echo "release ${TAG} carries no .deb yet: run the stage 1 task first" >&2
   exit 1
fi
echo "  stage-1 deb present (${DEBS})"

if ! gh secret list --repo "${MULLE_MINGW_GITHUB_REPO}" | cut -f1 \
      | grep -qxF "MULLE_CLANG_PROJECT_TOKEN"; then
   echo "MULLE_CLANG_PROJECT_TOKEN is not set on ${MULLE_MINGW_GITHUB_REPO}" >&2
   echo "it serves both workflows; restore it before the stage 2 retry:" >&2
   echo "  gh secret set MULLE_CLANG_PROJECT_TOKEN --repo ${MULLE_MINGW_GITHUB_REPO}" >&2
   exit 1
fi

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

# The build is the long part: native tblgen when the runner has none, then the
# cross build, then ISCC under wine, then a silent install round trip.
echo "watching run ${RUN_ID}"
gh run watch "${RUN_ID}" --repo "${MULLE_MINGW_GITHUB_REPO}" --exit-status

echo "OK: installer for ${TAG} uploaded to ${MULLE_CLANG_PROJECT_REPO}"
echo "    https://github.com/${MULLE_MINGW_GITHUB_REPO}/actions/runs/${RUN_ID}"
