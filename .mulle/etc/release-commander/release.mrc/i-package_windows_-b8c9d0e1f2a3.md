# Package Windows toolchain tarball

Create the distributable archive that gets attached to the compiler release:

```
mulle-clang-project-windows-<resolved VERSION>.tgz
```

This is the same manual artifact that used to be produced by hand from
`/opt/mulle-clang-project-windows/<version>`. Its archive root is:

```
opt/mulle-clang-project-windows/<version>/
```

so users install it exactly as documented before:

```bash
cd / && tar xfz mulle-clang-project-windows-<version>.tgz
cd /opt/mulle-clang-project-windows && ln -sf <version> latest
```

## Rules

- Only package the installed tree (the `.build` staging dir must already have
  been renamed and `latest` must point at the resolved version).
- Output goes to `MULLE_MINGW_DIST_DIR`.
- Write a `.sha256` next to the archive and verify the archive contains the
  expected compiler binary before declaring success.
