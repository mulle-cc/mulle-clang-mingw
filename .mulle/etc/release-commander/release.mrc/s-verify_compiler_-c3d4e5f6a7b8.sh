#!/bin/bash
set -e

: "${MULLE_CLANG_PROJECT_TAG:?must be set}"
: "${MULLE_CLANG_PROJECT_DIR:?must be set}"

DIR="${MULLE_CLANG_PROJECT_DIR}"
TAG="${MULLE_CLANG_PROJECT_TAG}"

cd "${DIR}"

if ! git rev-parse --verify --quiet "refs/tags/${TAG}" > /dev/null; then
   echo "tag ${TAG} not found locally in ${DIR}" >&2
   exit 1
fi

LOCAL="$(git rev-parse "refs/tags/${TAG}^{commit}")"

REMOTE="$(git ls-remote --tags origin "refs/tags/${TAG}" | awk '{print $1}' | head -1)"
REMOTE_PEELED="$(git ls-remote --tags origin "refs/tags/${TAG}^{}" | awk '{print $1}' | head -1)"

if [ -z "${REMOTE}" ]; then
   echo "tag ${TAG} is not pushed to origin (mulle-cc/mulle-clang-project)" >&2
   exit 1
fi

if [ "${LOCAL}" != "${REMOTE}" ] && [ "${LOCAL}" != "${REMOTE_PEELED}" ]; then
   echo "tag ${TAG} points to ${REMOTE} (peeled ${REMOTE_PEELED}) on origin," \
        "but ${LOCAL} locally" >&2
   exit 1
fi

echo "OK: tag ${TAG} -> ${LOCAL} on origin"
