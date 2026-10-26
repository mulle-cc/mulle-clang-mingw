# Update README and push branch

Point the mulle-clang-mingw defaults and documentation at the compiler branch,
commit, and push `MULLE_CLANG_BRANCH` to `origin`.

## Files

- `build-llvm.sh` — `LLVM_VERSION` default (the mulle branch, never `llvmorg-*`)
- `README.md` — `LLVM_VERSION=`, `/opt/mulle-clang-project-windows/<version>`,
  `ln -sfn <version> latest`, the local source checkout path, and the
  `LLVM_VERSION=mulle/<major.minor>` example

## Rules

- Work on `MULLE_CLANG_BRANCH`.
- Use the resolved `VERSION` from `.resolved.env` for install paths and asset
  names; use `MULLE_CLANG_BRANCH` for `LLVM_VERSION`.
- Commit only if something changed, with `new compiler version <version>`.
- Push the branch and verify the remote head equals local `HEAD`.
