# Figure out versions to release

Determine and cross-check all version values before touching any branch.

| Value | Source |
|---|---|
| `MULLE_CLANG_PROJECT_TAG` | compiler release tag, e.g. `23.1.3.0` |
| `MULLE_CLANG_BRANCH` | compiler branch, must be `mulle/<LLVM major.minor>` |
| `MULLE_MINGW_UPSTREAM_TAG` | `mstorsjo/llvm-mingw` date tag for that LLVM release (e.g. `20261006` for LLVM 23.1.3) |
| `MULLE_MINGW_UPSTREAM_LLVM_VERSION` | LLVM version of the compiler tag, e.g. `23.1.3` |
| `MULLE_MINGW_PREVIOUS_BRANCH` | branch to fork the new release branch from |
| `MULLE_MINGW_ARCHS` | architectures to build |

## Checks (the script does all of them)

1. The compiler tag exists locally in `MULLE_CLANG_PROJECT_DIR`.
2. The tag's release scripts bake the same version (`VERSION:-X.Y.Z.W`).
3. `MULLE_CLANG_BRANCH` equals `mulle/<LLVM major.minor>`.
4. The upstream date tag exists in `MULLE_MINGW_UPSTREAM_URL`.

If any check fails, stop and correct `db.json`. Do **not** guess values.
