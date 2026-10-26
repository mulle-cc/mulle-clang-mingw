# Install toolchain locally

Move the smoke-tested build from `${MULLE_MINGW_PREFIX_BASE}/.build` to its
final location and point `latest` at it.

The final directory is named after the `VERSION` baked into the built compiler
source, not after a git tag. That works the same for local and remote builds.

## Rules

- Only run this after the smoke test succeeded (`.smoke-ok` marker).
- Fail if the built `VERSION` disagrees with the version resolution result or
  with `MULLE_CLANG_PROJECT_VERSION` (when set).
- Remove any previous `${MULLE_MINGW_PREFIX_BASE}/${VERSION}`.
- `latest` is a relative symlink to the version directory.
- Write the resolved `VERSION` to `.resolved.env` for the packaging and upload
  tasks.
- Verify the installed `latest` compiler runs.
