#!/bin/bash
# Step 3/3 — verify the result, optionally tag, optionally push.
set -euo pipefail

: "Finalize and verify third-party upgrade"

: "${WORK_DIR:?set WORK_DIR}"
NEW_TAG="${NEW_TAG:-}"
TAG_MESSAGE="${TAG_MESSAGE:-upgrade from upstream}"
PUSH="${PUSH:-0}"
PUSH_REMOTE="${PUSH_REMOTE:-origin}"
PUSH_BRANCH="${PUSH_BRANCH:-}"

cd "${WORK_DIR}"

if git grep -n -E '^(<<<<<<< |=======|>>>>>>> )' -- . >/dev/null 2>&1; then
   echo "ERROR: conflict markers remain in the working tree:" >&2
   git grep -n -E '^(<<<<<<< |=======|>>>>>>> )' -- . >&2 || true
   exit 2
fi

dirty="$(git status --porcelain --untracked-files=no)"
if [ -n "${dirty}" ]; then
   echo "ERROR: tracked changes remain; commit them before finalizing:" >&2
   printf '%s\n' "${dirty}" >&2
   exit 2
fi

echo "branch: $(git branch --show-current)"
echo "HEAD:   $(git rev-parse --short HEAD)  $(git describe --tags --always HEAD 2>/dev/null || true)"

if [ -n "${NEW_TAG}" ]; then
   if git rev-parse --verify --quiet "refs/tags/${NEW_TAG}" >/dev/null; then
      echo "ERROR: tag ${NEW_TAG} already exists" >&2
      exit 2
   fi
   git tag -a "${NEW_TAG}" -m "${TAG_MESSAGE}"
   echo "created tag ${NEW_TAG}"
fi

if [ "${PUSH}" = "1" ]; then
   branch="${PUSH_BRANCH:-$(git branch --show-current)}"
   if [ -z "${branch}" ]; then
      echo "ERROR: detached HEAD; set PUSH_BRANCH" >&2
      exit 2
   fi
   git push "${PUSH_REMOTE}" "${branch}"
   if [ -n "${NEW_TAG}" ]; then
      git push "${PUSH_REMOTE}" "refs/tags/${NEW_TAG}"
   fi
   echo "pushed ${branch} to ${PUSH_REMOTE}"
else
   echo "PUSH not set; nothing pushed (use PUSH=1 PUSH_REMOTE=... PUSH_BRANCH=...)."
fi

echo "Finalize complete."
