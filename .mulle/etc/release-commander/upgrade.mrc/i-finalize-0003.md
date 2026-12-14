> **⚠️ MANDATORY: Before executing this task, reread `AGENTS.md` (aka `AI-EXECUTION.md`) in this bundle directory. It contains the authoritative execution protocol.**

## Step 3/3 — Finalize and verify

Checks that no conflict markers remain and that the tracked tree is clean, then:

- creates tag `NEW_TAG` if set,
- pushes the branch (and tag) only if `PUSH=1`.

It does **not** run the full build/test. That is the global release gate (Stage 3),
which is where the upgrade is actually validated.

This repo currently has an in-progress `release.mrc` change: commit or stash it
before step 2 so the merge is clean. Push with
`PUSH=1 PUSH_REMOTE=origin` (current branch).

