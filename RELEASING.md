# Releasing the Windows cross toolchain

This repository builds `mulle-cc/mulle-clang-project` (clang 23.1.7 plus the
mulle-objc runtime) as a **Linux-hosted cross compiler** that targets Windows.
The result is published as two assets on a release of the compiler repository,
`mulle-cc/mulle-clang-project`:

| asset | example (23.1.7.1) | for |
| --- | --- | --- |
| `mulle-clang-project-windows-<version>.tgz` | 132 MiB | unpacking anywhere, keeping several versions |
| `mulle-clang-project-windows-<version>-<dist>-<arch>.deb` | 78 MiB (587 MiB installed) | `apt install ./…deb` on a Debian/Ubuntu host, and CI runners |

Each asset has a `.sha256` next to it on the release. Both are made from the
same installed tree, so they cannot disagree about the compiler.

## Version model

LLVM's version has three components (`23.1.7`); the mulle point release adds a
fourth (`23.1.7.0`, `23.1.7.1`, …). The point version is the default of
`VERSION` in `clang/bin/cmake-ninja.linux` on the compiler branch — read it from
the branch, there is nothing to pin. Git tags and GitHub releases are
publishing artifacts only; a point release can be built, installed and packaged
locally while still untagged.

## Before you start

1. **The release must exist.** Neither path creates a tag or release, and
   neither writes release notes (run the compiler's release-notes task
   afterwards so the Windows install snippet is in the body).

   ``` bash   gh release create 23.1.7.1 --repo mulle-cc/mulle-clang-project \
      --title "mulle-clang 23.1.7.1" \
      --notes "Windows cross toolchain: tarball and Debian package."
   ```

2. **Decide how to run it** — GitHub Actions (below, preferred: it builds and
   packages on a clean runner) or the local release commander (fallback, and
   how a release was produced before the workflow existed).

## GitHub Actions

`.github/workflows/mulle-release.yml`, `workflow_dispatch` only. One job on a
[Namespace](https://namespace.so) runner, 8 h timeout — those runners are
self-hosted, so GitHub's six hour cap for hosted jobs does not apply.

### The token secret

The job writes to a **different repository** than the one it runs in, so
`GITHUB_TOKEN` is useless: GitHub scopes it to the repository running the
workflow, and `permissions:` in the workflow only widens that same token.
Create a secret named `MULLE_CLANG_PROJECT_TOKEN` in this repository:

``` bash
gh secret set MULLE_CLANG_PROJECT_TOKEN --repo mulle-cc/mulle-clang-mingw
```

Use a **classic** personal access token with the `public_repo` scope, minted
at
<https://github.com/settings/tokens/new?scopes=public_repo&description=mulle-clang-project-release>.

Both repositories are public, so `public_repo` is all the job needs: it reads
release assets and uploads the tarball, the deb and the installer to
`mulle-clang-project`. Add nothing else — in particular not `repo` (that widens
the token to every private repository the account can see), not `workflow`, not
`admin:*`. If the compiler repository were ever made private, the token would
have to grow to `repo`.

Fine-grained PATs are GitHub's preferred kind and would work here too
(resource owner `mulle-cc`, only `mulle-clang-project`, *Contents: Read and
write*), but they have not been reliable for this project and the classic
token is what the jobs are set up against.

A classic token carries an expiry you choose (7, 30, 60, 90 days, custom, or
none). A repository secret is read by **both** workflows, so one mint covers a
whole release — the deb from `mulle-release.yml` and the installer from
`mulle-windows-host.yml` — and deleting it afterwards leaves nothing behind:

``` bash
# 1. mint a classic PAT, public_repo only, expiry 7 days:
#    https://github.com/settings/tokens/new?scopes=public_repo&description=mulle-clang-project-release
# 2. store it (prompts, so the value stays out of history and logs)
gh secret set MULLE_CLANG_PROJECT_TOKEN --repo mulle-cc/mulle-clang-mingw

# 3. stage 1: tarball and deb
gh workflow run mulle-release.yml --repo mulle-cc/mulle-clang-mingw \
   -f tag=23.1.7.1 -f compiler_branch=mulle/23.1.7 -f expected_version=23.1.7.1
gh run watch --repo mulle-cc/mulle-clang-mingw

# 4. stage 2: downloads that deb back and cross-builds the Windows host
gh workflow run mulle-windows-host.yml --repo mulle-cc/mulle-clang-mingw \
   -f tag=23.1.7.1 -f compiler_branch=mulle/23.1.7
gh run watch --repo mulle-cc/mulle-clang-mingw

# 5. only now, once stage 2 has uploaded
gh secret delete MULLE_CLANG_PROJECT_TOKEN --repo mulle-cc/mulle-clang-mingw
```

Delete the secret **after** stage 2, not after stage 1: a stage-2 retry days
later would fail its release check with `403` otherwise. The 7 day expiry is
the backstop for a forgotten delete, so a staged release never leaves a
working credential in the repository settings. The release commander does this
sequence as tasks 11–13, including the delete. When the early release check does
start failing with `403` or `Bad credentials`, this secret is the first thing to
look at.

A per-release token does exist in this house, just not in a workflow: the
mulle-objc suite mints one by hand before a release and keeps it in the release
root as `github-token-exp-<yymmdd>` (see `/home/src/release/README.md`,
"Generate temporary github access token"). That token is a classic PAT carrying
`repo`, `workflow`, `write:packages` and `delete:packages`, because that release
spans eleven organizations. The copy in `/home/src/release` expired on
2026-10-17 and is not reusable. Do not copy it into the secret: the job here
needs only `public_repo`, and a broad token in repository secrets is a bigger
blast radius than this upload requires. Mint a narrow token of its own and note
its expiry date — the filename trick only works where a file exists to hold it.

Nothing in this repository mints a short-lived token automatically. There is no
GitHub App in the `mulle-cc` org except `namespace-managed-runners` (the runner
provider's), no workflow here uses `actions/create-github-app-token`, and the
`release-*.yml` files in the compiler repository are LLVM's inherited ones,
keyed to LLVM's own secrets. A `GITHUB_TOKEN` is minted per job but is scoped to
the repository running the workflow. Automatic short-lived tokens would mean
creating a GitHub App in `mulle-cc`, installing it on the compiler repository
with *Contents: read/write*, storing its client id and private key as two
secrets, and adding a token step to both workflows; the installation token
lives one hour and is revoked when the job ends, so there is no expiry date to
remember — at the price of that setup.

The workflow's own `permissions: contents: read` is deliberate: this repository
needs nothing more, and the secret carries the write access.

### Running it

``` bash
gh workflow run mulle-release.yml --repo mulle-cc/mulle-clang-mingw \
   -f tag=23.1.7.1 \
   -f compiler_branch=mulle/23.1.7 \
   -f expected_version=23.1.7.1
gh run watch --repo mulle-cc/mulle-clang-mingw
```

Inputs:

| input | required | default | meaning |
| --- | --- | --- | --- |
| `tag` | yes | — | release on `mulle-cc/mulle-clang-project` to attach to; the job fails in its second step if it does not exist, before spending an hour |
| `compiler_branch` | yes | `mulle/23.1.7` | branch or tag in the compiler repository to build |
| `expected_version` | no | empty | abort unless the built compiler reports exactly this point version |
| `runner` | yes | `nscloud-ubuntu-22.04-amd64-16x32` | Namespace machine label (`nscloud-<os>-<arch>-<shape>`) or `namespace-profile-<name>` profile |
| `archs` | yes | `i686 x86_64 armv7 aarch64` | target architectures |
| `upload` | no | `true` | uncheck to build and package only |

With `upload: false` the run still produces the artifacts: they are always
attached to the run itself for seven days.

``` bash
gh run download --repo mulle-cc/mulle-clang-mingw \
   -n toolchain-23.1.7.1 -D dist
```

### What the job does, and what it checks

1. checkout, then `gh release view` on the target release — fail fast.
2. Installs whatever is missing of clang, lld, ninja-build, cmake, `file` and
   the `-dev` packages of zlib, zstd and libxml2 (the shared `libLLVM` links
   against them), and `gh` itself if the image lacks it. Namespace images are
   not GitHub's images, so none of that is assumed.
3. `./build-all.sh "${RUNNER_TEMP}/toolchain"` with the same environment as the
   release commander: `CC/CXX=clang`, `LLVM_REPOSITORY` = the compiler
   repository URL, `LLVM_VERSION` = `compiler_branch`, `LLVM_BUILD_TYPE=Release`,
   `TOOLCHAIN_ARCHS` = `archs`.
4. Reads the version from the built `cmake-ninja.linux`, enforces
   `expected_version`, and logs the built commit.
5. Smoke test: driver and `ld.lld --version`, a C program for every requested
   architecture and a C++ program for x86_64, each verified to be a Windows
   binary with `file`.
6. Moves the build into the release layout
   (`…/opt/mulle-clang-project-windows/<version>` plus a relative `latest`
   symlink) under `$RUNNER_TEMP` — no `sudo`, no `/opt`.
7. Tarball with the same reproducible flags as the commander
   (`--owner=0 --group=0 --numeric-owner --sort=name --mtime=<compiler commit>`),
   and checks the archive root.
8. Deb via `./package-deb` (so `ROOT`, `OUTDIR`, `DIST`, `ARCH` behave the same
   as locally), requiring exactly one `.deb`, then writes both `.sha256`.
9. `gh release upload --clobber` with all four files, then verifies **each**
   uploaded asset's size against the local file and that both `.sha256`
   arrived.

The distro suffix comes from the runner image, so the default
`nscloud-ubuntu-22.04-…` shape yields `jammy` (`…-23.1.7.1-jammy-amd64.deb`)
and a 24.04-based shape yields `noble`. That changes the name and the glibc
floor, not the payload.

## Local release commander

The MRC bundle in `.mulle/etc/release-commander/release.mrc/` runs the same
chain on the build host; `db.json` is authoritative for order and environment.
Tasks 1–10: resolve source and version, verify branch, create the mulle branch,
build, smoke test, install to `/opt/mulle-clang-project-windows/<version>`,
update README and push, package tarball, package deb, upload.

Tasks 11–13 are the CI path from above, not an addition to it: `Run stage 1 on
GitHub Actions`, `Run stage 2 on GitHub Actions`, `Verify release and retire the
token`. Use one path or the other for a release — both install to the same prefix
and upload the same asset names. The bundle is referenced from an outer release
bundle through `MULLE_MINGW_MRC_DIR`; mrc bundles point at each other by path,
which is how `mulle-objc.mrc` refers to the compiler's own bundle.

- `MULLE_CLANG_SOURCE` may be a local path or URL. The install prefix is
  `MULLE_MINGW_PREFIX_BASE` (`/opt/mulle-clang-project-windows`), so tasks
  6–10 need write access there; artifacts go to `MULLE_MINGW_DIST_DIR`
  (`…/dist`).
- Task 4 requires a clean work tree. If the bundle itself is dirty, build from
  a detached worktree and run the later tasks against it.
- `.resolved.env` in the bundle carries `VERSION`/`SOURCE_COMMIT`/`SOURCE_KIND`
  between tasks (gitignored); the deb task writes `.deb.env` with the computed
  `DEB_ASSET` name, which the upload task reads instead of guessing.
- Upload attaches to the existing release on `MULLE_CLANG_PROJECT_REPO` with
  `--clobber` and does the same size and `.sha256` verification. Interactively
  it uses your own `gh` login.

`package-deb` can also be used by hand:

``` bash
ROOT=/opt/mulle-clang-project-windows OUTDIR=dist ./package-deb 23.1.7.1
```

Without a version argument it takes the version `latest` points at; without
`DIST`/`ARCH` it uses the host's.

## Verifying a release

``` bash
cd "$(mktemp -d)"
gh release download 23.1.7.1 --repo mulle-cc/mulle-clang-project \
   --pattern 'mulle-clang-project-windows-23.1.7.1*'
sha256sum -c *.sha256

# deb metadata and payload
dpkg-deb -f ./*.deb Package Version Architecture Installed-Size Depends
dpkg-deb -c ./*.deb | grep -E 'bin/clang-23$|/latest -> '

# the tarball unpacks to the same prefix the deb installs to
tar tzf ./*.tgz | head -3
```

The deb installs `/opt/mulle-clang-project-windows/<version>` and points
`latest` at it, which is the `LLVM_MINGW_ROOT` default in
`share/toolchain--linux-windows--x86_64-w64-mingw32--mulle-clang.cmake`, so a
consumer needs no configuration:

``` bash
sudo apt install ./mulle-clang-project-windows-23.1.7.1-noble-amd64.deb
/opt/mulle-clang-project-windows/latest/bin/x86_64-w64-mingw32-clang --version
```

Because the package owns `latest`, dpkg cannot install two versions side by
side; use the tarball for that. `Depends` is `libc6, libstdc++6, zlib1g,
libzstd1, libxml2`, taken from what `libLLVM.so.23.1` actually needs.

## Stage 2 — the Windows-hosted compiler and the installer

Stage 1 produces a compiler that runs on Linux and targets Windows. Stage 2
produces the compiler that runs *on* Windows — `mulle-clang.exe`,
`mulle-clang-cl.exe`, lld, the runtime DLLs and the builtins — and the Inno
Setup installer that puts it under
`{autopf}\mulle-objc\mulle-clang-project\<version>`.

`.github/workflows/mulle-windows-host.yml`, `workflow_dispatch` only, on the
same kind of Namespace runner:

| input | required | default | meaning |
| --- | --- | --- | --- |
| `tag` | yes | — | release carrying the stage-1 `.deb`; missing release or asset fails before anything is built |
| `compiler_branch` | yes | `mulle/23.1.7` | branch or tag in the compiler repository, checked out for the source |
| `runner` | yes | `nscloud-ubuntu-22.04-amd64-16x32` | as in stage 1 |
| `upload` | no | `true` | also attach the installer to the release |

It reads the same `MULLE_CLANG_PROJECT_TOKEN` secret as stage 1, so a release
needs one token, not two — and the secret has to survive until this job has
uploaded.

The job downloads `mulle-clang-project-windows-<version>-<dist>-amd64.deb` and
its `.sha256` from the release, verifies the checksum, `apt install`s it,
checks out `compiler_branch` and runs `./build-windows-host.sh`. That script is
the recipe measured in `WINDOWS-NATIVE-COMPILER-CROSS.md`:

- builds only `llvm-tblgen` and `clang-tblgen` natively when no native build
exists — the cross build cannot run them, so they have to be host binaries;
- cross-builds `clang` and `lld` with
`toolchain--linux-windows--x86_64-w64-mingw32--mulle-clang-host.cmake`, the
host-flipped toolchain file (the user-facing one force-caches compiler ids,
which leaves the version empty and trips LLVM's version check);
- finishes the prefix, which `cmake --install` on Linux gets wrong: real
`mulle-clang.exe`/`mulle-clang-cl.exe` copies (a symlink is not a file to
Windows, and CL mode comes from `argv[0]`), the mingw runtime DLLs beside the
tools, `ld.lld.exe` materialized, the compiler-rt builtins filled into both
`lib/clang/<n>/lib` layouts, and the two `*-w64-mingw32` sysroot directories
linked in: `cmake --install` produces neither, and without the sysroot the
payload cannot find `<stdio.h>`. ISCC follows those symlinks, so the setup
carries real files.

Then `./package-windows-installer` runs Inno Setup's `ISCC` under wine (the job
installs Inno 6.7.4 into its own `WINEPREFIX`) against
`mulle-clang-windows-x64.iss`, producing
`dist/mulle-clang-<version>-windows-x64.exe` plus `.sha256` — 883,648,465
bytes for 23.1.7.1, from a payload of about 1.5 GB.

Under wine, before uploading, the job verifies: `--version` reports the
resolved version with vendor `mulle`; a C program compiles **and links** with
`--target=x86_64-w64-windows-gnu` (no `-fuse-ld`, no `--rtlib` — lld and
compiler-rt are compiled-in defaults) into a `PE32+` executable that runs and
prints; the setup installs silently and adds its `bin` to the machine `PATH`,
the installed `mulle-clang-cl.exe` runs, and uninstall removes both the payload
and the `PATH` entry — polled, because Inno's uninstaller re-executes itself
from `%TEMP%` and `wine` returns before it has finished.

Limits worth knowing:

- unsigned — no certificate on the runner, and D4 of the matchplan defers code
  signing, so the setup is SmartScreen-warned;
- the MSVC ABI still needs Visual Studio: the payload has no import libraries,
  so CL mode takes headers, `link.exe` and the CRT from the SDK. The mingw
  target (`--target=x86_64-w64-windows-gnu`) is self-contained;
- x64 host only, no lldb and no clang-tools-extra in this payload;
- wine proves the installer's mechanics, not MSBuild integration, a `.vcxproj`
  build or winget.

## Caveats

- The workflow has not been exercised on GitHub yet: its packaging and upload
  steps were run locally against a real tree (including upload verification
  against a stand-in `gh`), but not the LLVM build itself, and no real asset has
  been uploaded to a compiler release from a runner. Treat the first dispatch
  as the test, with `upload: false` if you want to inspect the artifacts first.
- Neither path creates the release, tags the compiler, or writes release notes.
- The runner label has to exist in your Namespace workspace. An unknown label
  does not fail the job — nothing schedules it — so a dispatch that sits queued
  is a typo in `runner`, not a busy runner pool.
- The stage-2 chain has only been run by hand: the build script, the ISCC run
  and the install round trip were executed on a Linux host with wine, but never
  on a runner, and no Windows machine has seen the installer.
- This is stage 1 only. The Windows-hosted compiler (stage 2) is cross-built
  *from* this deb on a Linux runner, which additionally needs a host
  `llvm-tblgen`/`clang-tblgen` — the package deliberately ships neither (the
  installed tree keeps no `llvm-*` tools).
