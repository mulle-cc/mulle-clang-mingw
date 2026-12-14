# Resolve compiler source and version

Determine and cross-check the version values before touching any branch.

`MULLE_CLANG_SOURCE` may be either a local git checkout or a remote URL. Both
modes read the same `VERSION` from the compiler branch, so no tag or commit pin
is needed.

| Value | Source |
|---|---|
| `MULLE_CLANG_SOURCE` | local path or `https://...` URL of `mulle-clang-project` |
| `MULLE_CLANG_BRANCH` | compiler branch, must be `mulle/<LLVM major.minor>` |
| `MULLE_CLANG_PROJECT_VERSION` | optional override; if set it must match the branch |
| `MULLE_MINGW_UPSTREAM_TAG` | `mstorsjo/llvm-mingw` date tag for that LLVM release (e.g. `20261202` for LLVM 23.1.7) |
| `MULLE_MINGW_UPSTREAM_LLVM_VERSION` | LLVM version of the compiler branch, e.g. `23.1.7` |
| `MULLE_MINGW_PREVIOUS_BRANCH` | branch to fork the new release branch from |
| `MULLE_MINGW_ARCHS` | architectures to build |

## Checks (the script does all of them)

1. `MULLE_CLANG_BRANCH` exists in `MULLE_CLANG_SOURCE` (local ref or remote
   branch, depending on the source kind).
2. `clang/bin/cmake-ninja.linux` on the branch bakes the version
   (`VERSION:-X.Y.Z.W`); remote sources fetch only that blob.
3. `MULLE_CLANG_BRANCH` equals `mulle/<LLVM major.minor>`.
4. The upstream date tag exists in `MULLE_MINGW_UPSTREAM_URL`.

The resolved `VERSION`, branch commit SHA, and source kind are written to
`.resolved.env` in the bundle for the following tasks.

If any check fails, stop and correct `db.json`. Do **not** guess values.
