> **⚠️ MANDATORY: Before executing this task, reread `AGENTS.md` (aka `AI-EXECUTION.md`) in this bundle directory. It contains the authoritative execution protocol.**

## Step 2/3 — Apply the upstream upgrade

Applies the target recorded by step 1 (`/home/src/srcO/mulle-cc/mulle-clang-mingw/.git/mulle-upgrade-target`) to the working branch
using `APPLY_MODE=merge`.

- Tracked working-tree changes abort the step (commit/stash first). `ALLOW_DIRTY=1`
  is only for a deliberate override.
- A merge/rebase conflict stops the step with continue/abort instructions. Nothing
  is discarded.

Merge `upstream/master` into the current `mulle/...` branch. Expect conflicts in
the build scripts / wrapper files when upstream changes them.

