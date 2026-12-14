#!/bin/bash
# Step 2/3 — apply the recorded upstream target to the working branch.
# Stops (without discarding anything) on a dirty tree or a conflict.
set -euo pipefail

: "Apply upstream upgrade"

: "${WORK_DIR:?set WORK_DIR}"
TARGET_RECORD="${TARGET_RECORD:-${WORK_DIR}/.git/mulle-upgrade-target}"
APPLY_MODE="${APPLY_MODE:-merge}"
ALLOW_DIRTY="${ALLOW_DIRTY:-0}"

cd "${WORK_DIR}"

if [ ! -f "${TARGET_RECORD}" ]; then
   echo "ERROR: no target recorded; run step 1 first (${TARGET_RECORD})" >&2
   exit 2
fi
target="$(cat "${TARGET_RECORD}")"
git rev-parse --verify --quiet "${target}^{commit}" >/dev/null || {
   echo "ERROR: recorded target '${target}' is not a commit" >&2
   exit 2
}

dirty="$(git status --porcelain --untracked-files=no)"
if [ -n "${dirty}" ]; then
   if [ "${ALLOW_DIRTY}" != "1" ]; then
      echo "ERROR: tracked changes present; refusing to ${APPLY_MODE}." >&2
      echo "Commit or stash them first (or set ALLOW_DIRTY=1 deliberately)." >&2
      printf '%s\n' "${dirty}" >&2
      exit 3
   fi
   echo "WARNING: ALLOW_DIRTY=1; tracked changes are present."
fi

branch="$(git branch --show-current)"
echo "Applying ${target} onto '${branch}' via ${APPLY_MODE} ..."

rc=0
case "${APPLY_MODE}" in
   merge)       git merge --no-ff --no-edit "${target}" || rc=$? ;;
   rebase)      git rebase "${target}" || rc=$? ;;
   cherry-pick) git cherry-pick "${target}" || rc=$? ;;
   *) echo "ERROR: unknown APPLY_MODE '${APPLY_MODE}' (merge|rebase|cherry-pick)" >&2; exit 2 ;;
esac

if [ "${rc}" -ne 0 ]; then
   echo "" >&2
   echo "APPLY FAILED (rc=${rc}): resolve the conflict, then continue or abort." >&2
   git status --short >&2 || true
   case "${APPLY_MODE}" in
      rebase)      echo "  continue: git rebase --continue    abort: git rebase --abort" >&2 ;;
      cherry-pick) echo "  continue: git cherry-pick --continue    abort: git cherry-pick --abort" >&2 ;;
      merge)       echo "  continue: resolve + git commit    abort: git merge --abort" >&2 ;;
   esac
   exit 3
fi

echo "Applied cleanly."
