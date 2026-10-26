# Upload tarball to compiler release

Attach `mulle-clang-project-windows-<resolved VERSION>.tgz` (and its
`.sha256`) to the compiler GitHub release `<resolved VERSION>` on
`MULLE_CLANG_PROJECT_REPO`.

## Rules

- The release must already exist. This task does **not** create it; tag and
  release the compiler first (a point release may still be untagged while you
  build and package locally).
- Upload idempotently (`--clobber`) and verify the uploaded asset size equals
  the local file size.
- Do **not** write release notes here. The compiler release-notes task must be
  re-run afterwards so the Windows install snippet is included in the body.
