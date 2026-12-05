# Next session — nothing pending

Saved 2026-12-05. No-paste resume: when the user says **"resume"**, **"start"** or **"continue where we left off"**, read this file, give a **one-line summary**, **CONFIRM before executing** (never auto-run), verify each precondition mechanically and report drift, then run the saved prompt.

## THE SAVED PROMPT (execute verbatim)

```text
claude-glm-wrapper: maintenance only. No further installs on any machine. uninstall.sh exists and has never been run with --apply.
applied lessons: PROJECT_HANDOFF.md §4

Preconditions:
1) `git status --short` → empty
2) `git rev-list --count --left-right origin/main...HEAD` → `0 0`

Run: report that nothing is pending. If the user wants to clean the machine, show `bash uninstall.sh` (dry run) first, and have them run `--apply` themselves in a plain WSL terminal.
```
