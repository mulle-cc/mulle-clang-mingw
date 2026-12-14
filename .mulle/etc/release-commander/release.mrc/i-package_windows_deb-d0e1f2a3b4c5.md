# Package Windows toolchain deb

Create the Debian package of the installed tree, for the Linux hosts that
consume the cross compiler:

```
mulle-clang-project-windows-<resolved VERSION>-<dist>-<arch>.deb
```

## Why a second artifact

The tarball stays the portable form: extract it anywhere, keep several
versions around. The deb is what a CI runner installs before cross-building
the Windows-hosted compiler, and what a Debian/Ubuntu developer installs with
`apt install ./...deb`. Both are produced from
`${MULLE_MINGW_PREFIX_BASE}/<version>` after the install task moved it into
place, so they cannot disagree about the compiler.

## Rules

- Only package the installed tree, exactly like the tarball. Fail if `latest`
  does not point at the resolved version.
- Use the repository's `package-deb`; do not re-derive the control file here.
  It installs to `opt/mulle-clang-project-windows/<version>` and adds the
  `latest` symlink, so the compiler finds its sysroot and resource directory.
- Output goes to `MULLE_MINGW_DIST_DIR`, with a `.sha256` next to it.
- The distro and architecture suffix is computed at packaging time, not
  configured, so record the resulting file name in
  `${MULLE_MINGW_DIST_DIR}/.deb.env`. The upload task reads it instead of
  guessing.
- Before declaring success, verify that `dpkg-deb` parses the package, that it
  contains `.../bin/clang-23` and the `latest -> <version>` symlink, and that
  `apt`/`dpkg` would see the dependencies. The archive is 588M installed and
  takes tens of seconds to build; a silently wrong payload costs a full upload
  and a broken install on the consumer side.
