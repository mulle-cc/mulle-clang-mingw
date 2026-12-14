> **⚠️ MANDATORY: Before executing this task, reread `AGENTS.md` (aka `AI-EXECUTION.md`) in this `.mrc` bundle directory. It contains the authoritative execution protocol. Do NOT rely on memory after context compaction.**

# Run stage 1 on GitHub Actions

Build, package and upload the Windows cross toolchain with
`mulle-release.yml` on a Namespace runner, instead of doing tasks 4-10 of this
bundle on the build host. Same outputs: the tarball and the deb, each with its
`.sha256`, attached to compiler release `<tag>`.

Use this when the release is going out through CI. Do **not** run both paths for
the same release: tasks 4-9 install to `/opt/mulle-clang-project-windows` and
upload the same asset names.

## Rules

- The compiler release must already exist. Neither this task nor the workflow
  creates it, and neither writes release notes.
- `MULLE_CLANG_PROJECT_TOKEN` must be set on the workflow repository. It is a
  classic PAT with only the `public_repo` scope; both repositories are public.
  The value cannot be read back, so this task checks presence and the run proves
  the rest. **Do not delete it here** — `Run stage 2` needs it too.
- Mint the token with a short expiry (7 days is enough for a release) and delete
  the secret in `Verify release and retire the token`. A stale secret is the
  usual cause of a `403` in the workflow's first step.
- The runner label must exist in the Namespace workspace. An unknown label does
  not fail — nothing schedules — so a run that stays queued is a typo, not a busy
  pool.
- `MULLE_MINGW_UPLOAD=false` builds and packages without touching the release;
  the four artifacts still come back as run artifacts for seven days.

## What the script does

`s-run_stage_1_on_g-d1e2f3a45b6c.sh`:

1. takes `VERSION` from `.resolved.env` (written by the version task), and the
   tag from `MULLE_CLANG_PROJECT_TAG`, defaulting to that version;
2. fails early when the compiler release is missing, before spending a dispatch;
3. fails early when the secret is not set, printing the mint instruction;
4. records the newest existing run, dispatches, and waits until a *different*
   run id appears — `gh workflow run` does not report what it created;
5. `gh run watch --exit-status`, so a red or timed-out run fails this task;
6. prints the run URL.

## Authoritative values

| variable | source |
|---|---|
| `VERSION` | `${bundle}/.resolved.env`, written by `Resolve compiler source and version` |
| `MULLE_CLANG_PROJECT_TAG` | the release to attach to; defaults to `VERSION` |
| `MULLE_MINGW_GITHUB_REPO` | `mulle-cc/mulle-clang-mingw`, from `db.json` |
| `MULLE_CLANG_PROJECT_REPO` | `mulle-cc/mulle-clang-project`, from `db.json` |
| `MULLE_MINGW_RUNNER` | `nscloud-ubuntu-22.04-amd64-16x32`, from `db.json` |
