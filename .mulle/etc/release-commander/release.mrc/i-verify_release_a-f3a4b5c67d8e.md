> **⚠️ MANDATORY: Before executing this task, reread `AGENTS.md` (aka `AI-EXECUTION.md`) in this `.mrc` bundle directory. It contains the authoritative execution protocol. Do NOT rely on memory after context compaction.**

# Verify release and retire the token

Last task of the CI path. Confirms the release carries the complete Windows set
with consistent checksums, then removes the write credential from the workflow
repository, so a finished release leaves no live token behind.

## Rules

- Run this **after** stage 2, never after stage 1: both workflows read the same
  secret, and deleting it early breaks a stage-2 retry until it is set again.
- Deletion is the point of the task. The token was minted with a short expiry as
  a backstop, but a forgotten secret is a working credential sitting in the
  repository settings for as long as it lasts. `MULLE_MINGW_KEEP_TOKEN=1` keeps it
  — only when more runs are still expected for this release.
- This checks integrity, not correctness of the payload: it compares the
  uploaded `.sha256` files against the digests GitHub computed at upload. Whether
  the installer actually works is answered by the stage-2 run's own smoke test
  and silent install/uninstall round trip.
- Do not download the assets here. The installer is 883 MB and the digests make
  that unnecessary.

## What the script does

`s-verify_release_a-f3a4b5c67d8e.sh`:

1. resolves `VERSION` and the tag as the other CI tasks do;
2. takes the deb's asset name from `${MULLE_MINGW_DIST_DIR}/.deb.env` (the
   packaging task's record), falling back to the only `.deb` on the release, since
   the distro suffix is computed from the build host;
3. requires all three assets — `mulle-clang-project-windows-<version>.tgz`,
   `mulle-clang-project-windows-<version>-<dist>-amd64.deb`,
   `mulle-clang-<version>-windows-x64.exe` — and each `.sha256`;
4. downloads only the `.sha256` files and compares each recorded hash with the
   asset's server-side `digest`, so a truncated or replaced upload is caught;
5. `gh secret delete MULLE_CLANG_PROJECT_TOKEN` unless `MULLE_MINGW_KEEP_TOKEN=1`.

## Authoritative values

| variable | source |
|---|---|
| `VERSION` | `${bundle}/.resolved.env` |
| `DEB_ASSET` | `${MULLE_MINGW_DIST_DIR}/.deb.env`, written by `Package Windows toolchain deb` |
| `EXE_ASSET` | `mulle-clang-<version>-windows-x64.exe`, the name `package-windows-installer` produces |
| `MULLE_MINGW_GITHUB_REPO` | `mulle-cc/mulle-clang-mingw`, from `db.json` |
