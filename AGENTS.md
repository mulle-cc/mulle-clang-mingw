# AGENTS.md

mulle-clang Windows cross toolchain: an `llvm-mingw` fork that builds
`mulle-cc/mulle-clang-project` (clang + mulle-objc runtime) for Windows.

## Version model

- LLVM version is three components (`23.1.7`); the mulle point release adds a
  fourth (`23.1.7.0`, `23.1.7.1`, ...).
- The point version lives on the compiler branch in
  `clang/bin/cmake-ninja.linux` (`VERSION="${VERSION:-23.1.7.1}"`). Read it from
  the branch; do not require a tag or commit pin.
- Git tags (`23.1.7.0`, ...) are publishing artifacts only. A point release may
  be built and installed locally while still untagged.
- Check local vs remote branch before assuming a version:
  `git -C <compiler> rev-parse mulle/23.1.7` vs
  `git ls-remote --heads <compiler-remote> mulle/23.1.7`.

## Building from local or remote source

`LLVM_REPOSITORY` may be a local path or a git URL; `LLVM_VERSION` may be a
branch. Both modes use the same commands:

```bash
CC=clang CXX=clang++ \
LLVM_REPOSITORY=/path/to/mulle-clang-project \   # or https://github.com/...
LLVM_VERSION=mulle/23.1.7 \
LLVM_BUILD_TYPE=Release \
TOOLCHAIN_ARCHS="i686 x86_64 armv7 aarch64" \
   ./build-all.sh /opt/mulle-clang-project-windows/23.1.7.1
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
9. Package Windows toolchain deb
10. Upload tarball and deb to compiler release
11. Run stage 1 on GitHub Actions
12. Run stage 2 on GitHub Actions
13. Verify release and retire the token

- `MULLE_CLANG_SOURCE` accepts a local path or URL; version resolution reads
  the branch tip (remote mode fetches only the version blob).
- `.resolved.env` holds `VERSION`/`SOURCE_COMMIT`/`SOURCE_KIND` between tasks
  and is gitignored.
- Install/package/upload name everything after the resolved `VERSION`.
- The tarball is `mulle-clang-project-windows-<version>.tgz` with archive root
  `opt/mulle-clang-project-windows/<version>/`, plus `.sha256`.
- The deb is `mulle-clang-project-windows-<version>-<dist>-<amd64>.deb`, made
  from the same installed tree by `package-deb`, plus `.sha256`. Its computed
  name is recorded in `${MULLE_MINGW_DIST_DIR}/.deb.env` for the upload task.
- Upload attaches to an existing compiler release on
  `mulle-cc/mulle-clang-project`; it does not create the release.
- The same chain runs on GitHub: `.github/workflows/mulle-release.yml`
  (`workflow_dispatch`) runs on a Namespace runner (`runner` input, default
  `nscloud-ubuntu-22.04-amd64-16x32`), builds under `$RUNNER_TEMP`, packages, and uploads to
  the compiler release using `MULLE_CLANG_PROJECT_TOKEN` — a classic PAT with
  the `public_repo` scope (both repositories are public; `repo` only if the
  compiler repo ever goes private), because `GITHUB_TOKEN` is scoped to this
  repo. Neither path creates the release or writes release notes.
- Tasks 11–13 are the CI path, an alternative to tasks 4–10 rather than an
  addition: they dispatch `mulle-release.yml` and `mulle-windows-host.yml`, watch
  each run to completion, then check the release's assets against their `.sha256`
  and delete the secret. One minted token serves both runs, so the secret is only
  removed by task 13.
- An outer release bundle references this one through `MULLE_MINGW_MRC_DIR`, the
  same way `mulle-objc.mrc` points at
  `${MULLE_CLANG_DIR}/mulle-clang-project/.mulle/etc/release-commander/release.mrc`:
  bundles are referenced by path, there is no include mechanism.
- `RELEASING.md` is the human-facing description of both paths; update it when
  tasks, inputs or asset names change.
- Task 4 requires a clean work tree. If the bundle itself has uncommitted
  changes, build from a detached worktree (`git worktree add --detach ...`) and
  run the smoke/install tasks against it.

## Stage 2: Windows-host compiler and installer

- `./build-windows-host.sh` cross-builds a Windows-**host** clang + lld from
  the stage-1 tree (`STAGE1_ROOT`, the deb's `/opt` tree) into
  `./windows-stage`; `--no-build` reinstalls and re-finishes an existing build
  tree. The recipe is `WINDOWS-NATIVE-COMPILER-CROSS.md`.
- It needs host `llvm-tblgen`/`clang-tblgen`: it reuses
  `llvm-project/llvm/build/bin` when present, else builds both into
  `build-tblgen`. The payload ships no `llvm-*` tools.
- The six fix-ups after `cmake --install` are not optional: real
  `mulle-clang.exe`/`mulle-clang-cl.exe` copies, runtime DLLs into `bin`, a real
  `lib/clang` directory, a materialized `ld.lld.exe`, builtins in both
  `lib/clang/<n>/lib` layouts, and the two `*-w64-mingw32` sysroot symlinks —
  without the last one the payload cannot find `<stdio.h>`.
- `./package-windows-installer` runs ISCC against `mulle-clang-windows-x64.iss`
  to `dist/mulle-clang-<version>-windows-x64.exe` (+ `.sha256`). On Linux that
  is wine with Inno in `${WINEPREFIX:-~/.wine-inno}`; set `ISCC` for a native
  one.
- `.github/workflows/mulle-windows-host.yml` installs the stage-1 deb from the
  release, runs both scripts, smoke-tests under wine, and does a silent
  install/uninstall round trip before uploading.

## Shell gotchas

- `cleanup() { [ -n "$TMP" ] && rm -rf "$TMP"; }` makes a script exit 1 when
  `TMP` is empty via the EXIT trap. Use `if`.
- Branch names contain `/`; use `sed 's|...|...|'`, not `/` delimiters.
- Launch long builds with `setsid` and poll separately. Adding `sleep` to the
  launching shell call still hits the tool timeout even though the job survives.
