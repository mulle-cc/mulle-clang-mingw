# Build Windows cross toolchain

Build the full cross toolchain from `MULLE_CLANG_PROJECT_DIR` at
`MULLE_CLANG_PROJECT_TAG` into a staging prefix.

## Important

`build-llvm.sh` only checks out `LLVM_VERSION` when `llvm-project/` does **not**
exist. A stale `llvm-project/` from an older release is silently reused. The
script therefore removes the known download/build directories first.

## What the script does

1. Verifies the work tree is clean and on `MULLE_CLANG_BRANCH`.
2. Removes `llvm-project`, `mingw-w64`, `lldb-mi`, `libffi`, `cpython*`,
   `python-native` and `toolchain` so nothing stale is reused.
3. Runs `build-all.sh` with:
   - `LLVM_REPOSITORY=${MULLE_CLANG_PROJECT_DIR}`
   - `LLVM_VERSION=${MULLE_CLANG_PROJECT_TAG}`
   - `TOOLCHAIN_ARCHS=${MULLE_MINGW_ARCHS}`
4. Builds into `${MULLE_MINGW_PREFIX_BASE}/${MULLE_CLANG_PROJECT_TAG}.build`.
5. Writes a `.build-ok` marker on success.

Expect 40-90 minutes. The MRC log will be large.
