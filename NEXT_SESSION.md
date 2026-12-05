# Next session — nothing mandatory (office/notebook install remains)

Saved 2026-12-02 14:43 CST. No-paste resume: when the user says **"resume"**, **"start"** or **"continue where we left off"**, read this file, give a **one-line summary**, **CONFIRM before executing** (never auto-run), verify each precondition mechanically and report drift, then run the saved prompt. A leading `ultrathink.` cannot fire from a file read, so apply maximum reasoning effort yourself.

## THE SAVED PROMPT (execute verbatim)

```text
ultrathink. claude-glm-wrapper: 2.7.0 maintenance entering. home is installed; office and notebook were never checked.
applied lessons: wiki/concept/syncing-a-source-tree-delivers-the-installer-not-what-the-installer-installs.md, PROJECT_HANDOFF.md §4, §7
source_session_id: 304135a3-76bd-4ea3-88d5-1976abe031e1

Preconditions:
1) `git status --short` → empty, or only PROJECT_HANDOFF.md, PROJECT_LOG.md, NEXT_SESSION.md, logs/
2) `git rev-list --count --left-right origin/main...HEAD` → `0 0`
3) `hostname` → says which machine this is
4) `ls ~/.local/bin/claude-glm-*` → exactly 5-turbo, 5.3, 5.4 means this machine is done

Run: If this machine is not done, tell the user to run `bash install.sh` in a plain WSL terminal (2, then y, then 2); otherwise report nothing pending.

Follow-up: optional — GitHub Actions is disabled and the repo is public (HANDOFF §4).
```
