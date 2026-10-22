# Update README and push branch

Point the mulle-clang-mingw defaults and documentation at the new compiler
version, commit, and push `MULLE_CLANG_BRANCH` to `origin`.

## Files

- `build-llvm.sh` — `LLVM_VERSION` default (mulle-clang tag, never `llvmorg-*`)
- `README.md` — `LLVM_VERSION=`, `/opt/mulle-clang-project-windows/<tag>`,
  `ln -sfn <tag> latest`, the local source checkout path, and the
  `LLVM_VERSION=mulle/<major.minor>` example

## Rules

- Work on `MULLE_CLANG_BRANCH`.
- Commit only if something changed, with `new compiler version <tag>`.
- Push the branch and verify the remote head equals local `HEAD`.
