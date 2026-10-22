# Create mulle branch from upstream

Put the `mulle-clang-mingw` checkout on `MULLE_CLANG_BRANCH` and merge the
upstream llvm-mingw release tag `MULLE_MINGW_UPSTREAM_TAG` into it.

## Rules

- If the branch does not exist, create it from `MULLE_MINGW_PREVIOUS_BRANCH`.
- Never take upstream's `llvmorg-*` LLVM pin. `build-llvm.sh` must keep building
  `mulle-cc/mulle-clang-project` at `MULLE_CLANG_PROJECT_TAG`.
- The only known conflict in `build-llvm.sh` is resolved by keeping the mulle
  side (`git checkout --ours`); any other conflict is an error and aborts the
  merge.
- The merge is committed with a message naming the upstream tag and LLVM
  version.

The script is idempotent: if the upstream tag is already an ancestor of the
branch it only re-applies the mulle defaults to `build-llvm.sh`.
