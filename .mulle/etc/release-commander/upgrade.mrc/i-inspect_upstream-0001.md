> **⚠️ MANDATORY: Before executing this task, reread `AGENTS.md` (aka `AI-EXECUTION.md`) in this bundle directory. It contains the authoritative execution protocol.**

## Step 1/3 — Inspect upstream and record the target

Map entry: `mulle-cc/mulle-clang-mingw` (`mrc` strategy).
Work dir: `/home/src/srcO/mulle-cc/mulle-clang-mingw`
Upstream: `upstream` = `https://github.com/mstorsjo/llvm-mingw.git` (ref `upstream/master`)

This step is **read-only** for tracked files. It:

1. adds the `upstream` remote if it is missing,
2. fetches tags/commits from it,
3. prints the commits between the merge-base and the target ref,
4. records the target commit in `/home/src/srcO/mulle-cc/mulle-clang-mingw/.git/mulle-upgrade-target`.

Nothing is merged yet. If the commit list is empty the dependency is already up to
date, and steps 2 and 3 will be no-ops.

`upstream` is `mstorsjo/llvm-mingw`; the mulle branch is `mulle/<llvm-version>`
(currently `mulle/23.1.7`). This merges llvm-mingw upstream into the mulle branch.
The *compiler major* upgrade is a separate `upgrade.mrc` inside `llvm-project/`.

