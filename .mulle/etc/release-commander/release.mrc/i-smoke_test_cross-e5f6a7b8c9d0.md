# Smoke test cross toolchain

Verify the staging toolchain in `${MULLE_MINGW_PREFIX_BASE}/${MULLE_CLANG_PROJECT_TAG}.build`.

## Checks

1. `--version` reports the expected compiler.
2. A C hello world compiles for every arch in `MULLE_MINGW_ARCHS` and produces
   a PE/COFF executable.
3. A C++ hello world (libc++, `std::vector`) compiles for `x86_64`.
4. If `wine` is installed, both `x86_64` executables run and print the expected
   output. The dynamic `libc++.dll`/`libunwind.dll` are copied next to the
   executable first.

On success the script writes a `.smoke-ok` marker which the install task requires.
If `wine` is missing the run tests are skipped with a warning; compilation is
still mandatory.
