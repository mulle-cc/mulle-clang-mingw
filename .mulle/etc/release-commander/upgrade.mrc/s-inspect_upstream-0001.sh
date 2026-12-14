#!/bin/bash
# Step 1/3 — fetch the upstream and record the target commit.
# Read-only with respect to tracked files (it may add the upstream remote).
set -euo pipefail

: "Inspect upstream and record target"

: "${WORK_DIR:?set WORK_DIR}"
: "${UPSTREAM_REMOTE:?set UPSTREAM_REMOTE}"
: "${UPSTREAM_URL:?set UPSTREAM_URL}"
UPSTREAM_REF="${UPSTREAM_REF:-${UPSTREAM_REMOTE}/master}"
TARGET_RECORD="${TARGET_RECORD:-${WORK_DIR}/.git/mulle-upgrade-target}"

cd "${WORK_DIR}"

if ! git remote get-url "${UPSTREAM_REMOTE}" >/dev/null 2>&1; then
   echo "adding remote ${UPSTREAM_REMOTE} -> ${UPSTREAM_URL}"
   git remote add "${UPSTREAM_REMOTE}" "${UPSTREAM_URL}"
fi

echo "fetching ${UPSTREAM_REMOTE} ..."
git fetch --tags --prune "${UPSTREAM_REMOTE}"

if ! git rev-parse --verify --quiet "${UPSTREAM_REF}^{commit}" >/dev/null; then
   echo "ERROR: upstream ref '${UPSTREAM_REF}' not found after fetch" >&2
   exit 2
fi

target="$(git rev-parse "${UPSTREAM_REF}")"
base="$(git merge-base HEAD "${target}" || true)"
if [ -z "${base}" ]; then
   echo "ERROR: no merge-base between HEAD and ${UPSTREAM_REF}" >&2
   exit 2
fi

desc() { git describe --tags --always "$1" 2>/dev/null || git rev-parse --short "$1"; }

echo ""
echo "branch:     $(git branch --show-current)"
echo "HEAD:       $(git rev-parse --short HEAD)  $(desc HEAD)"
echo "upstream:   ${UPSTREAM_REF} = $(git rev-parse --short "${target}")  $(desc "${target}")"
echo "merge-base: $(git rev-parse --short "${base}")"
echo ""
echo "--- commits in ${UPSTREAM_REF} not yet applied ---"
git --no-pager log --oneline "${base}..${target}" | head -200 || true
count="$(git rev-list --count "${base}..${target}" || echo 0)"
echo "--- ${count} commit(s) to apply ---"

printf '%s\n' "${target}" > "${TARGET_RECORD}"
echo "recorded target ${target} in ${TARGET_RECORD}"

if [ "${count}" -eq 0 ]; then
   echo "Already up to date; steps 2 and 3 will be no-ops."
fi
