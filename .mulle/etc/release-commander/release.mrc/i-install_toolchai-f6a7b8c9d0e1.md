# Install toolchain locally

Move the smoke-tested build from `${MULLE_MINGW_PREFIX_BASE}/${MULLE_CLANG_PROJECT_TAG}.build`
to its final location and point `latest` at it.

## Rules

- Only run this after the smoke test succeeded (`.smoke-ok` marker).
- Remove any previous `${MULLE_MINGW_PREFIX_BASE}/${MULLE_CLANG_PROJECT_TAG}`.
- `latest` is a relative symlink to the version directory.
- Verify the installed `latest` compiler runs.
