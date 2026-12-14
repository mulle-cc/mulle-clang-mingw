# Upload tarball and deb to compiler release

Attach both Windows cross toolchain artifacts, each with its `.sha256`, to the
compiler GitHub release `<resolved VERSION>` on `MULLE_CLANG_PROJECT_REPO`:

```
mulle-clang-project-windows-<resolved VERSION>.tgz
mulle-clang-project-windows-<resolved VERSION>-<dist>-<arch>.deb
```

## Rules

- The release must already exist. This task does **not** create it; tag and
  release the compiler first (a point release may still be untagged while you
  build and package locally).
- Read the deb's file name from `${MULLE_MINGW_DIST_DIR}/.deb.env`, written by
  the deb packaging task. Do not reconstruct it: the distro suffix is computed
  from the build host.
- Upload idempotently (`--clobber`) and verify each uploaded asset size equals
  the local file size, and that both `.sha256` files arrived.
- The target is a different repository from the one this bundle lives in, so
  the credentials must reach it. Interactively that is the developer's own
  `gh` login. On a GitHub runner `GITHUB_TOKEN` is scoped to the repository
  running the workflow and cannot write there: pass a token with
  `Contents: read/write` on `MULLE_CLANG_PROJECT_REPO` (fine-grained PAT or an
  App installation token) as `GH_TOKEN` for that step. `permissions:` in the
  workflow YAML governs only the token GitHub mints for its own repository and
  does not help here.
- Do **not** write release notes here. The compiler release-notes task must be
  re-run afterwards so the Windows install snippet is included in the body.
