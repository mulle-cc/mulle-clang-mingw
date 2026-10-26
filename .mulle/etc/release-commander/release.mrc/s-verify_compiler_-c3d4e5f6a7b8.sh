#!/bin/bash
set -e

: "${MULLE_CLANG_SOURCE:?must be set}"
: "${MULLE_CLANG_BRANCH:?must be set}"

BUNDLE="$(cd "$(dirname "$0")" && pwd)"
SOURCE="${MULLE_CLANG_SOURCE}"
BRANCH="${MULLE_CLANG_BRANCH}"

if [ -f "${BUNDLE}/.resolved.env" ]; then
   . "${BUNDLE}/.resolved.env"
fi

case "${SOURCE}" in
*://*)
   REMOTE_COMMIT="$(git ls-remote --heads "${SOURCE}" "refs/heads/${BRANCH}" \
      | awk '{print $1}' | head -1)"
   if [ -z "${REMOTE_COMMIT}" ]; then
      echo "branch ${BRANCH} not found in ${SOURCE}" >&2
      exit 1
   fi
   if [ -n "${SOURCE_COMMIT}" ] && [ "${REMOTE_COMMIT}" != "${SOURCE_COMMIT}" ]; then
      echo "branch ${BRANCH} moved: ${SOURCE_COMMIT} -> ${REMOTE_COMMIT}" >&2
      echo "re-run the version resolution task" >&2
      exit 1
   fi
   echo "OK: ${BRANCH} -> ${REMOTE_COMMIT} on ${SOURCE}"
   ;;
*)
   if [ ! -d "${SOURCE}" ]; then
      echo "local source ${SOURCE} does not exist" >&2
      exit 1
   fi
   LOCAL="$(git -C "${SOURCE}" rev-parse "refs/heads/${BRANCH}^{commit}" 2> /dev/null \
      || git -C "${SOURCE}" rev-parse "${BRANCH}^{commit}")"
   if [ -n "${SOURCE_COMMIT}" ] && [ "${LOCAL}" != "${SOURCE_COMMIT}" ]; then
      echo "branch ${BRANCH} moved: ${SOURCE_COMMIT} -> ${LOCAL}" >&2
      echo "re-run the version resolution task" >&2
      exit 1
   fi
   echo "local ${BRANCH} -> ${LOCAL}"
   git -C "${SOURCE}" log -1 --oneline "${LOCAL}"

   if git -C "${SOURCE}" remote get-url origin > /dev/null 2>&1; then
      ORIGIN="$(git -C "${SOURCE}" ls-remote --heads origin "${BRANCH}" \
         | awk '{print $1}' | head -1)"
      if [ -z "${ORIGIN}" ]; then
         echo "WARNING: ${BRANCH} is not pushed to origin" >&2
      elif [ "${ORIGIN}" != "${LOCAL}" ]; then
         echo "WARNING: origin ${BRANCH} is ${ORIGIN}, local is ${LOCAL} (unpushed)" >&2
      else
         echo "origin ${BRANCH} is in sync"
      fi
   fi
   echo "OK: ${BRANCH} -> ${LOCAL} in ${SOURCE}"
   ;;
esac
