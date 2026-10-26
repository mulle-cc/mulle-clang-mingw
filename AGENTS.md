# AGENTS.md

mulle-clang Windows cross toolchain: an `llvm-mingw` fork that builds
`mulle-cc/mulle-clang-project` (clang + mulle-objc runtime) for Windows.

## Version model

- LLVM version is three components (`23.1.3`); the mulle point release adds a
  fourth (`23.1.3.0`, `23.1.3.1`, ...).
- The point version lives on the compiler branch in
  `clang/bin/cmake-ninja.linux` (`VERSION="${VERSION:-23.1.3.1}"`). Read it from
  the branch; do not require a tag or commit pin.
- Git tags (`23.1.3.0`, ...) are publishing artifacts only. A point release may
  be built and installed locally while still untagged.
- Check local vs remote branch before assuming a version:
  `git -C <compiler> rev-parse mulle/23.1.3` vs
  `git ls-remote --heads <compiler-remote> mulle/23.1.3`.

## Building from local or remote source

`LLVM_REPOSITORY` may be a local path or a git URL; `LLVM_VERSION` may be a
branch. Both modes use the same commands:

```bash
CC=clang CXX=clang++ \
LLVM_REPOSITORY=/path/to/mulle-clang-project \   # or https://github.com/...
LLVM_VERSION=mulle/23.1.3 \
LLVM_BUILD_TYPE=Release \
TOOLCHAIN_ARCHS="i686 x86_64 armv7 aarch64" \
   ./build-all.sh /opt/mulle-clang-project-windows/23.1.3.1
```

- `build-llvm.sh` fetches remote branches with
  `git fetch --depth 1 origin "$LLVM_VERSION"` + `git checkout FETCH_HEAD`;
  slashed branch names work.
- It only checks out `LLVM_VERSION` when `llvm-project/` does **not** exist.
  Remove `llvm-project mingw-w64 lldb-mi libffi cpython* python-native
  toolchain` before a build that must use a different ref.
- A full four-arch rebuild takes roughly 10-15 minutes on a fast machine.
- Record provenance with the built SHA
  (`git -C llvm-project rev-parse HEAD`). `clang --version` also embeds the
  compiler repo path and commit.

## Install layout

- Toolchains live in `/opt/mulle-clang-project-windows/<version>`; `latest` is a
  relative symlink to the current version.
- Installed size is ~588M. The install ships `.build` staging -> version dir in
  one move, then relinks `latest`.

## Release workflow

The release automation is the MRC bundle at
`.mulle/etc/release-commander/release.mrc/` (`db.json` order is authoritative):

1. Resolve compiler source and version
2. Verify compiler branch
3. Create mulle branch from upstream
4. Build Windows cross toolchain
5. Smoke test cross toolchain
6. Install toolchain locally
7. Update README and push branch
8. Package Windows toolchain tarball
9. Upload tarball to compiler release

- `MULLE_CLANG_SOURCE` accepts a local path or URL; version resolution reads
  the branch tip (remote mode fetches only the version blob).
- `.resolved.env` holds `VERSION`/`SOURCE_COMMIT`/`SOURCE_KIND` between tasks
  and is gitignored.
- Install/package/upload name everything after the resolved `VERSION`.
- The tarball is `mulle-clang-project-windows-<version>.tgz` with archive root
  `opt/mulle-clang-project-windows/<version>/`, plus `.sha256`.
- Upload attaches to an existing compiler release on
  `mulle-cc/mulle-clang-project`; it does not create the release.
- Task 4 requires a clean work tree. If the bundle itself has uncommitted
  changes, build from a detached worktree (`git worktree add --detach ...`) and
  run the smoke/install tasks against it.

## Shell gotchas

- `cleanup() { [ -n "$TMP" ] && rm -rf "$TMP"; }` makes a script exit 1 when
  `TMP` is empty via the EXIT trap. Use `if`.
- Branch names contain `/`; use `sed 's|...|...|'`, not `/` delimiters.
- Launch long builds with `setsid` and poll separately. Adding `sleep` to the
  launching shell call still hits the tool timeout even though the job survives.
