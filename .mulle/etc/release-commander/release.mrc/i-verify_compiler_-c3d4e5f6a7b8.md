# Verify compiler branch

The Windows toolchain is built from a moving branch, so record exactly which
commit is being shipped and make sure it is the one version resolution saw.

## Procedure

1. Read `.resolved.env` from the version resolution task.
2. Local source: resolve `refs/heads/MULLE_CLANG_BRANCH` and compare it with the
   resolved `SOURCE_COMMIT`. Warn if `origin` is ahead/behind (building an
   unpushed local branch is allowed).
3. Remote source: resolve the branch with `git ls-remote` and compare it with
   the resolved `SOURCE_COMMIT`.
4. Fail if the branch moved since resolution; re-run the first task.

Do **not** create or push tags here. The distribution version comes from the
branch, not from a git tag.
