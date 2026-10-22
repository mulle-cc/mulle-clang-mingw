# Verify compiler tag on GitHub

The Windows toolchain is built from the compiler tag, so the tag must be on
GitHub (`mulle-cc/mulle-clang-project`) and point at the same commit as the
local compiler checkout.

## Procedure

1. Resolve the local tag commit in `MULLE_CLANG_PROJECT_DIR`.
2. Resolve the tag on `origin`.
3. Fail if the tag is missing remotely or points to a different commit.

Do **not** create or push tags here. If the tag is missing, tag the compiler
branch first (in the compiler repository) and re-run this task.
