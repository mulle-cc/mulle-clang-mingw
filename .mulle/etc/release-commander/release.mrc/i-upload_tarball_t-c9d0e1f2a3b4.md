# Upload tarball to compiler release

Attach `mulle-clang-project-windows-<MULLE_CLANG_PROJECT_TAG>.tgz` (and its
`.sha256`) to the compiler GitHub release `MULLE_CLANG_PROJECT_TAG` on
`MULLE_CLANG_PROJECT_REPO`.

## Rules

- The tag must already exist on GitHub (task 2 verified this).
- If the release does not exist yet, create it for the existing tag.
- Upload idempotently (`--clobber`) and verify the uploaded asset size equals
  the local file size.
- Do **not** write release notes here. The compiler release-notes task must be
  re-run afterwards so the Windows install snippet is included in the body.
