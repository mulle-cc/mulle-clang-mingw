> **⚠️ MANDATORY: Before executing this task, reread `AGENTS.md` (aka `AI-EXECUTION.md`) in this `.mrc` bundle directory. It contains the authoritative execution protocol. Do NOT rely on memory after context compaction.**

# Run stage 2 on GitHub Actions

Turn the stage-1 deb into the Windows-hosted compiler and the Inno Setup
installer with `mulle-windows-host.yml`, and attach the setup to the same
compiler release.

Stage 2 consumes stage 1's output rather than rebuilding it: the job downloads
`mulle-clang-project-windows-<version>-<dist>-amd64.deb` plus its `.sha256` from
the release, verifies the checksum, and installs it as `STAGE1_ROOT`. Run
`Run stage 1 on GitHub Actions` first.

## Rules

- **The same `MULLE_CLANG_PROJECT_TOKEN` serves both workflows.** Do not delete it
  after stage 1. A stage-2 retry a day later would otherwise fail its release
  check with `403`; restore it with `gh secret set` if it is gone.
- Production here is unsigned: no certificate on the runner, so SmartScreen warns.
  That is expected for this release, not a failure to fix in the task.
- What the run proves under wine: `--version`, a C program that compiles, links
  and runs as `PE32+`, and a silent install/uninstall round trip including the
  machine `PATH` entry. It does **not** prove MSBuild integration, a `.vcxproj`
  build or winget — no Windows machine is involved.
- `MULLE_MINGW_UPLOAD=false` builds the installer without attaching it; the setup
  still comes back as a run artifact.

## What the script does

`s-run_stage_2_on_g-e2f3a4b56c7d.sh`:

1. resolves `VERSION` and the tag exactly as the stage-1 task does;
2. fails when the release is missing, and fails when it carries no `.deb` — the
   job would otherwise spend a dispatch and a checkout before noticing;
3. fails when the secret is missing, with the restore instruction;
4. dispatches with `tag`, `compiler_branch`, `runner` and `upload`, waits for the
   new run id, and `gh run watch --exit-status`es it.

## Authoritative values

| variable | source |
|---|---|
| `VERSION` | `${bundle}/.resolved.env` |
| `MULLE_CLANG_PROJECT_TAG` | the release carrying stage 1's deb; defaults to `VERSION` |
| `MULLE_MINGW_GITHUB_REPO` | `mulle-cc/mulle-clang-mingw`, from `db.json` |
| `MULLE_MINGW_RUNNER` | namespace runner label, from `db.json` |
