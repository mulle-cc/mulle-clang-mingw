#!/bin/bash
set -e

: "${MULLE_CLANG_PROJECT_TAG:?must be set}"
: "${MULLE_MINGW_PREFIX_BASE:?must be set}"
: "${MULLE_MINGW_ARCHS:?must be set}"

TAG="${MULLE_CLANG_PROJECT_TAG}"
PREFIX="${MULLE_MINGW_PREFIX_BASE}/${TAG}.build"

if [ ! -f "${PREFIX}/.build-ok" ]; then
   echo "no successful build marker at ${PREFIX}/.build-ok" >&2
   exit 1
fi

CLANG="${PREFIX}/bin/x86_64-w64-mingw32-clang"
"${CLANG}" --version | grep -q 'clang version' || {
   echo "unexpected --version output" >&2
   exit 1
}
echo "version OK: $("${CLANG}" --version | head -1)"

TMP="$(mktemp -d /tmp/mulle-mingw-smoke.XXXXXX)"
trap 'rm -rf "${TMP}"' EXIT

cat > "${TMP}/hello.c" <<'EOF'
#include <stdio.h>
int main(void) { printf("hello from mulle-clang-mingw\n"); return 0; }
EOF

cat > "${TMP}/hello.cpp" <<'EOF'
#include <iostream>
#include <vector>
int main() {
    std::vector<int> v{1, 2, 3};
    int sum = 0;
    for (int x : v) sum += x;
    std::cout << "cpp ok " << sum << "\n";
}
EOF

for t in ${MULLE_MINGW_ARCHS}; do
   "${PREFIX}/bin/${t}-w64-mingw32-clang" "${TMP}/hello.c" -o "${TMP}/hello-${t}.exe"
   file "${TMP}/hello-${t}.exe" | grep -q 'MS Windows' || {
      echo "not a Windows executable for ${t}" >&2
      exit 1
   }
   echo "compiled C for ${t}: $(file -b "${TMP}/hello-${t}.exe")"
done

"${PREFIX}/bin/x86_64-w64-mingw32-clang++" "${TMP}/hello.cpp" -o "${TMP}/hello-cpp.exe"
cp "${PREFIX}/x86_64-w64-mingw32/bin/libc++.dll" \
   "${PREFIX}/x86_64-w64-mingw32/bin/libunwind.dll" "${TMP}/"

if command -v wine > /dev/null 2>&1; then
   export WINEPREFIX="${TMP}/wine"
   export WINEDEBUG=-all
   out="$(cd "${TMP}" && wine hello-x86_64.exe)"
   echo "${out}"
   echo "${out}" | grep -q 'hello from mulle-clang-mingw' || {
      echo "x86_64 wine run failed" >&2
      exit 1
   }
   out="$(cd "${TMP}" && wine hello-cpp.exe)"
   echo "${out}"
   echo "${out}" | grep -q 'cpp ok 6' || {
      echo "x86_64 C++ wine run failed" >&2
      exit 1
   }
else
   echo "WARNING: wine not installed, skipping run tests"
fi

touch "${PREFIX}/.smoke-ok"
echo "OK: smoke test passed for ${PREFIX}"
