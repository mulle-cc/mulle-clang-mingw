#!/bin/sh
#
# Build a compiler that RUNS ON WINDOWS from the Linux-hosted cross compiler
# installed by the stage-1 deb, and finish the prefix into an installer
# payload.
#
#   ./build-windows-host.sh [--no-build] [--prefix DIR]
#
# Environment:
#   STAGE1_ROOT      Linux-host cross toolchain, i.e. the deb's /opt tree
#                    (default /opt/mulle-clang-project-windows/latest)
#   PREFIX           payload to produce (default <repo>/windows-stage)
#   BUILD_DIR        CMake build tree
#                    (default llvm-project/llvm/build-win-host)
#   NATIVE_TOOL_DIR  directory holding host llvm-tblgen and clang-tblgen; built
#                    into llvm-project/llvm/build-tblgen/bin when unset
#   JOBS             parallel compile jobs (default: all cores)
#   VERSION          point version (default: what STAGE1_ROOT points at)
#
# --no-build reuses BUILD_DIR and only reinstalls and finishes the prefix,
# which is what a payload change needs.
#
# The recipe and the five fix-ups are the ones measured in
# WINDOWS-NATIVE-COMPILER-CROSS.md: clang and lld only, X86 target only, one
# link job at a time (each link is large, several at once exhaust the machine),
# and the post-install repairs a Linux `cmake --install` leaves behind.

set -e

REPO="$(cd "$(dirname "$0")" && pwd)"

do_build=1
while [ $# -gt 0 ]; do
   case "$1" in
   --no-build)
      do_build=0
      ;;
   --prefix)
      shift
      PREFIX="$1"
      ;;
   *)
      echo "$0: unknown argument $1" >&2
      exit 1
      ;;
   esac
   shift
done

die()
{
   echo "$0: $*" >&2
   exit 1
}

: "${STAGE1_ROOT:=/opt/mulle-clang-project-windows/latest}"
[ -d "${STAGE1_ROOT}" ] || die "no toolchain at ${STAGE1_ROOT} (install the stage-1 deb)"
STAGE1_ROOT="$(cd "${STAGE1_ROOT}" && pwd)"
[ -x "${STAGE1_ROOT}/bin/x86_64-w64-mingw32-clang" ] \
   || die "no x86_64-w64-mingw32-clang in ${STAGE1_ROOT}"

: "${PREFIX:=${REPO}/windows-stage}"
: "${BUILD_DIR:=${REPO}/llvm-project/llvm/build-win-host}"
: "${JOBS:=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}"

if [ -z "${VERSION}" ]; then
   VERSION="$(basename "$(readlink -f "${STAGE1_ROOT}")")"
fi
SUFFIX=""
case "${VERSION}" in
*.*.*.*)
   SUFFIX=".${VERSION##*.}"
   ;;
esac

LLVM_SRC="${REPO}/llvm-project/llvm"
[ -d "${LLVM_SRC}" ] || die "no llvm-project checkout (CHECKOUT_ONLY=1 ./build-llvm.sh)"
TOOLCHAIN_FILE="${REPO}/toolchain--linux-windows--x86_64-w64-mingw32--mulle-clang-host.cmake"
[ -f "${TOOLCHAIN_FILE}" ] || die "missing ${TOOLCHAIN_FILE}"

#
# llvm-tblgen and clang-tblgen run on the build host, so they cannot come from
# the cross build. Reuse a native build when there is one, otherwise build just
# those two into their own tree -- a fraction of a native LLVM build.
#
if [ -z "${NATIVE_TOOL_DIR}" ]; then
   for dir in "${LLVM_SRC}/build/bin" "${LLVM_SRC}/build-tblgen/bin"; do
      if [ -x "${dir}/llvm-tblgen" ] && [ -x "${dir}/clang-tblgen" ]; then
         NATIVE_TOOL_DIR="${dir}"
         break
      fi
   done
fi
if [ -z "${NATIVE_TOOL_DIR}" ]; then
   NATIVE_TOOL_DIR="${LLVM_SRC}/build-tblgen/bin"
   if [ ! -x "${NATIVE_TOOL_DIR}/llvm-tblgen" ] || [ ! -x "${NATIVE_TOOL_DIR}/clang-tblgen" ]; then
      echo "=== building llvm-tblgen and clang-tblgen"
      cmake -S "${LLVM_SRC}" -B "${LLVM_SRC}/build-tblgen" -G Ninja \
         -DCMAKE_BUILD_TYPE=Release \
         -DLLVM_TARGETS_TO_BUILD=X86 \
         -DLLVM_ENABLE_PROJECTS=clang \
         -DLLVM_ENABLE_ZLIB=OFF \
         -DLLVM_ENABLE_ZSTD=OFF \
         -DLLVM_ENABLE_LIBXML2=OFF \
         -DLLVM_ENABLE_TERMINFO=OFF \
         -DLLVM_ENABLE_LIBEDIT=OFF \
         -DLLVM_INCLUDE_TESTS=OFF \
         -DLLVM_INCLUDE_BENCHMARKS=OFF
      cmake --build "${LLVM_SRC}/build-tblgen" \
         --target llvm-tblgen clang-tblgen -- -j"${JOBS}"
   fi
fi
echo "=== native tools: ${NATIVE_TOOL_DIR}"

if [ "${do_build}" = 1 ]; then
   echo "=== configuring the Windows-host build"
   cmake -S "${LLVM_SRC}" -B "${BUILD_DIR}" -G Ninja \
      -DCMAKE_TOOLCHAIN_FILE="${TOOLCHAIN_FILE}" \
      -DLLVM_MINGW_ROOT="${STAGE1_ROOT}" \
      -DCMAKE_BUILD_TYPE=Release \
      -DLLVM_ENABLE_PROJECTS="clang;lld" \
      -DLLVM_TARGETS_TO_BUILD=X86 \
      -DLLVM_NATIVE_TOOL_DIR="${NATIVE_TOOL_DIR}" \
      -DLLVM_ENABLE_ZLIB=OFF \
      -DLLVM_ENABLE_ZSTD=OFF \
      -DLLVM_ENABLE_LIBXML2=OFF \
      -DLLVM_ENABLE_TERMINFO=OFF \
      -DLLVM_ENABLE_LIBEDIT=OFF \
      -DLLVM_PARALLEL_LINK_JOBS=1 \
      -DCLANG_VENDOR=mulle \
      -DCLANG_VERSION_SUFFIX="${SUFFIX}" \
      -DCLANG_DEFAULT_LINKER=lld \
      -DCLANG_DEFAULT_RTLIB=compiler-rt \
      -DCMAKE_INSTALL_PREFIX="${PREFIX}"

   echo "=== building"
   cmake --build "${BUILD_DIR}" -- -j"${JOBS}"
fi

if [ -e "${PREFIX}" ] && [ -n "$(ls -A "${PREFIX}" 2>/dev/null)" ] &&
   [ ! -f "${PREFIX}/.mulle-windows-host" ]; then
   die "${PREFIX} is not empty and was not produced by this script"
fi
rm -rf "${PREFIX}"
mkdir -p "${PREFIX}"

echo "=== installing into ${PREFIX}"
cmake --install "${BUILD_DIR}" --prefix "${PREFIX}"

#
# Finish the prefix. `cmake --install` ran on Linux, so five things differ from
# an install done on Windows.
#
echo "=== finishing the prefix"
BIN="${PREFIX}/bin"

# 1. The mulle names as real files. Symlinks are not files to Windows, and CL
#    mode is selected from argv[0], so this copy is the mode switch.
[ -f "${BIN}/clang.exe" ] || die "no ${BIN}/clang.exe"
if [ ! -e "${BIN}/clang-cl.exe" ]; then
   cp -p "${BIN}/clang.exe" "${BIN}/clang-cl.exe"
fi
cp -p "${BIN}/clang.exe" "${BIN}/mulle-clang.exe"
rm -f "${BIN}/mulle-clang-cl.exe"
cp -pL "${BIN}/clang-cl.exe" "${BIN}/mulle-clang-cl.exe"

# 2. The mingw runtime DLLs live in <root>/x86_64-w64-mingw32/bin, not in bin.
#    Same rule as llvm-mingw's prepare-cross-toolchain.sh: copy the DLLs beside
#    the tools. Windows resolves imports from the executable's own directory
#    first, so bin/libc++.dll needs no PATH entry.
RTL="${STAGE1_ROOT}/x86_64-w64-mingw32/bin"
if [ -d "${RTL}" ]; then
   for dll in "${RTL}"/*.dll; do
      [ -e "${dll}" ] || continue
      cp -p "${dll}" "${BIN}/"
   done
fi
[ -e "${BIN}/libc++.dll" ] || die "no libc++.dll in ${RTL} or the payload"

# 3. lib/clang must stay a real directory: symlinked, clang silently drops its
#    resource include directory and <malloc.h> fails on mm_malloc.h.
RESOURCES="$(ls -d "${PREFIX}"/lib/clang/*/ 2>/dev/null | head -1)"
[ -n "${RESOURCES}" ] || die "no lib/clang/<version> in the prefix"
[ -L "${RESOURCES%/}" ] && die "${RESOURCES%/} is a symlink, clang needs a real directory"
CLANG_VERSION="$(basename "${RESOURCES%/}")"

# 4. lld picks GNU or MSVC flavor from argv[0]. The Linux install leaves
#    ld.lld.exe a symlink to lld.exe (or the other way round), and Windows
#    ignores Linux symlinks, so materialize the name the driver calls.
cd "${BIN}"
rm -f ld64.lld.exe lld-link.exe wasm-ld.exe
[ -L ld.lld.exe ] && rm -f ld.lld.exe
if [ ! -e ld.lld.exe ]; then
   [ -e lld.exe ] || die "neither ld.lld.exe nor lld.exe in ${BIN}"
   mv lld.exe ld.lld.exe
fi
rm -f lld.exe

# 5. compiler-rt is not part of this build, so the builtins come from the cross
#    toolchain. Fill both layouts: the driver picks one per target triple.
SRCLIB="${STAGE1_ROOT}/lib/clang/${CLANG_VERSION}/lib/windows"
[ -d "${SRCLIB}" ] || die "no builtins in ${SRCLIB}"
mkdir -p "${PREFIX}/lib/clang/${CLANG_VERSION}/lib/windows"
mkdir -p "${PREFIX}/lib/clang/${CLANG_VERSION}/lib/x86_64-w64-windows-gnu"
cp -a "${SRCLIB}/." "${PREFIX}/lib/clang/${CLANG_VERSION}/lib/windows/"
cp "${SRCLIB}/libclang_rt.builtins-x86_64.a" \
   "${PREFIX}/lib/clang/${CLANG_VERSION}/lib/x86_64-w64-windows-gnu/libclang_rt.builtins.a"

# 6. The target sysroot. Without it the compiler cannot find <stdio.h>, and a
#    compiler that cannot find its headers is not a payload. The trial build
#    linked the two directories in instead of copying ~8k files; ISCC follows
#    the symlinks when it compiles the setup, so the installer carries real
#    files while the build tree stays cheap.
for sysroot in generic-w64-mingw32 x86_64-w64-mingw32; do
   [ -d "${STAGE1_ROOT}/${sysroot}" ] || die "no ${sysroot} in ${STAGE1_ROOT}"
   rm -rf "${PREFIX}/${sysroot}"
   ln -s "${STAGE1_ROOT}/${sysroot}" "${PREFIX}/${sysroot}"
done

echo "=== checking the payload"
for file in bin/mulle-clang.exe bin/mulle-clang-cl.exe bin/ld.lld.exe \
            bin/libc++.dll \
            generic-w64-mingw32/include/stdio.h \
            x86_64-w64-mingw32/lib \
            "lib/clang/${CLANG_VERSION}/lib/x86_64-w64-windows-gnu/libclang_rt.builtins.a"; do
   [ -e "${PREFIX}/${file}" ] || die "missing ${file}"
done
[ -L "${PREFIX}/bin/mulle-clang-cl.exe" ] && die "mulle-clang-cl.exe is a symlink"

if command -v file > /dev/null 2>&1; then
   case "$(file -b "${PREFIX}/bin/mulle-clang.exe")" in
   "PE32+"*)
      ;;
   *)
      die "mulle-clang.exe is not a Windows executable: $(file -b "${PREFIX}/bin/mulle-clang.exe")"
      ;;
   esac
fi

echo "${VERSION}" > "${PREFIX}/.mulle-windows-host"
echo "=== ${PREFIX}: mulle-clang ${VERSION} for Windows (x86_64)"
echo "=== try it under wine: wine ${PREFIX}/bin/mulle-clang.exe --version"
