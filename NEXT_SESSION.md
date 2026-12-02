# Next session — run the 2.7.0 installer

Saved 2026-12-02 14:40 CST. No-paste resume: when the user says **"resume"**, **"start"** or **"continue where we left off"**, do this and nothing else first:

1. Read this file and give a **one-line summary** of the saved state.
2. **Confirm with the user before executing anything** — never auto-run.
3. Verify each precondition mechanically and report any drift.
4. Then run the saved prompt. A leading `ultrathink.` cannot fire from a file read, so apply maximum reasoning effort yourself.

Superseded: every earlier prompt (the 2026-08-17 three-SPEC prompt, and all 2026-10-31 prompts — all done and pushed). Do not re-run any of them.

---

## THE SAVED PROMPT (execute verbatim)

```text
ultrathink. claude-glm-wrapper: 2.7.0 (pre-GLM-5 wrappers removed) is committed and pushed. Check whether this machine has run it.
applied lessons: wiki/concept/syncing-a-source-tree-delivers-the-installer-not-what-the-installer-installs.md, PROJECT_HANDOFF.md §4-§7

Preconditions:
1) `git status --short` → empty
2) `git rev-list --count --left-right origin/main...HEAD` → `0 0`
3) `ls ~/.local/bin/claude-glm-4* 2>/dev/null` → empty means WSL is done
4) on WSL, `ls /mnt/c/Users/juhur/.local/bin/claude-glm-4* 2>/dev/null` → empty means Windows is done

Run: If old wrappers remain, tell the user to run `bash install.sh` in a plain WSL terminal (2, then y, then 2); otherwise report nothing pending.

Follow-up (optional): GitHub Actions is disabled; the repo is public (HANDOFF §4).
```
