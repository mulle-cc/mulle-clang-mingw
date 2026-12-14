# Cross-compile an LLVM/Clang that RUNS ON WINDOWS from a Linux host.
#
# The host-flipped sibling of
# toolchain--linux-windows--x86_64-w64-mingw32--mulle-clang.cmake. That file is
# for mulle-sde projects that build Windows *programs*; this one builds the
# compiler itself, so the output is PE32+ instead of ELF. The user-facing file
# stays untouched for the projects it was written for.
#
# Used by build-windows-host.sh, which passes LLVM_MINGW_ROOT=<stage-1 root>.
# Not shipped in any release: installing and running the produced .exe needs no
# CMake and no toolchain file.
#
# Differences from the user-facing file, each marked CHANGED below: compiler
# detection is left alone, the mulle compiler-id variables are gone, and the
# module path is guarded. Everything else is borrowed unchanged.

set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR x86_64)

set(TRIPLET x86_64-w64-mingw32)

# CMake 3.24+ uses -external:I for Clang on Windows, which llvm-mingw rejects.
set(CMAKE_INCLUDE_SYSTEM_FLAG_C "-isystem " CACHE STRING "C system include flag" FORCE)
set(CMAKE_INCLUDE_SYSTEM_FLAG_CXX "-isystem " CACHE STRING "CXX system include flag" FORCE)

list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES
     CMAKE_INCLUDE_SYSTEM_FLAG_C
     CMAKE_INCLUDE_SYSTEM_FLAG_CXX
     CMAKE_C_COMPILER_FRONTEND_VARIANT
     CMAKE_CXX_COMPILER_FRONTEND_VARIANT)

# CHANGED: the user-facing file force-caches CMAKE_C_COMPILER_ID and
# CMAKE_CXX_COMPILER_ID to "Clang". That suppresses compiler detection, leaves
# CMAKE_CXX_COMPILER_VERSION empty, and makes LLVM's CheckCompilerVersion.cmake
# fail with "VERSION_LESS 5.0" -- which is why the build then needs
# -DLLVM_FORCE_USE_OLD_TOOLCHAIN=ON. With those two lines gone, detection
# reports "Clang 23.1.7" and the flag is unnecessary.
#
# The frontend variant stays forced: that is what keeps CMake from treating
# this compiler as MSVC-line and using /flags.
set(CMAKE_C_COMPILER_FRONTEND_VARIANT "GNU" CACHE STRING "C compiler frontend" FORCE)
set(CMAKE_CXX_COMPILER_FRONTEND_VARIANT "GNU" CACHE STRING "CXX compiler frontend" FORCE)

# CHANGED: dropped MULLE_C_COMPILER_ID / MULLE_CXX_COMPILER_ID "MULLECLANG".
# They exist for Objective-C detection in mulle projects' Platform modules; no
# file in the LLVM fork reads them.

# CHANGED: the user-facing file points CMAKE_MODULE_PATH at
# ${CMAKE_CURRENT_LIST_DIR}/Platform. No LLVM build needs a Platform module, so
# only add the directory if it is actually there.
if(EXISTS "${CMAKE_CURRENT_LIST_DIR}/Platform")
    set(CMAKE_MODULE_PATH "${CMAKE_CURRENT_LIST_DIR}/Platform" ${CMAKE_MODULE_PATH})
endif()

# Root of the Linux-host cross toolchain (the stage-1 deb's install)
if(NOT DEFINED LLVM_MINGW_ROOT)
    if(DEFINED ENV{MULLE_CROSS_COMPILER_ROOT})
        set(LLVM_MINGW_ROOT $ENV{MULLE_CROSS_COMPILER_ROOT})
    elseif(DEFINED ENV{LLVM_MINGW_ROOT})
        set(LLVM_MINGW_ROOT $ENV{LLVM_MINGW_ROOT})
    else()
        set(LLVM_MINGW_ROOT "/opt/mulle-clang-project-windows/latest")
    endif()
endif()

message(STATUS "Using LLVM-Mingw root: ${LLVM_MINGW_ROOT}")

set(CMAKE_C_COMPILER   ${LLVM_MINGW_ROOT}/bin/${TRIPLET}-clang CACHE FILEPATH "C compiler" FORCE)
set(CMAKE_CXX_COMPILER ${LLVM_MINGW_ROOT}/bin/${TRIPLET}-clang++ CACHE FILEPATH "CXX compiler" FORCE)
set(CMAKE_RC_COMPILER  ${LLVM_MINGW_ROOT}/bin/${TRIPLET}-windres CACHE FILEPATH "RC compiler" FORCE)

set(CMAKE_FIND_ROOT_PATH
    ${LLVM_MINGW_ROOT}/${TRIPLET}
    ${LLVM_MINGW_ROOT}/generic-w64-mingw32
    ${LLVM_MINGW_ROOT}
)

set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM BOTH)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY BOTH)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE BOTH)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE BOTH)

set( BUILD_SHARED_LIBS OFF CACHE BOOL "Build static libraries for Windows by default too")
set( CMAKE_STATIC_LIBRARY_SUFFIX ".a" CACHE STRING "Build and search static libraries with .a")

# With BUILD_SHARED_LIBS=OFF every LLVM library carries its own copy of the
# runtime, so the mingw DLLs are what the executables actually import.
set(CLANG_DEFAULT_LINKER lld CACHE STRING "Use lld by default, the payload ships no ld")

# Prevent CMake from treating this as MSVC
set(MSVC FALSE)
set(CMAKE_COMPILER_IS_MINGW TRUE)
set(MINGW TRUE)

# Only linker hint, C++ only: <root>/bin ships lld as a Linux ELF with ld.lld
# and lld-link beside it, so cross links resolve.
set(CMAKE_CXX_FLAGS_INIT "-fuse-ld=lld")
