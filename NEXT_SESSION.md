# Next session — install GLM-5.4 on this machine

Saved 2026-11-28 10:10 CST. No-paste resume: when the user says **"resume"**, **"start"** or **"continue where we left off"**, do this and nothing else first:

1. Read this file and give a **one-line summary** of the saved state.
2. **Confirm with the user before executing anything** — never auto-run.
3. Verify each precondition mechanically and report any drift.
4. Then run the saved prompt. A leading `ultrathink.` cannot fire from a file read, so apply maximum reasoning effort yourself.

Superseded: every earlier prompt (the 2026-08-17 three-SPEC prompt, and all 2026-10-31 prompts — all done and pushed). Do not re-run any of them.

---

## THE SAVED PROMPT (execute verbatim)

```text
ultrathink. claude-glm-wrapper: Phase 21 (GLM-5.4 wrapper, ccg → 5.4) is committed and pushed (`b618d32`) but installed on no machine. Check whether THIS machine has it; if not, offer to install it.
applied lessons: wiki/concept/a-cleanup-that-deletes-lines-needs-an-enumerated-allowlist-proven-against-history.md, wiki/concept/a-green-ci-check-can-mean-nothing-ran.md, PROJECT_HANDOFF.md §4-§7
source_session_id: 304135a3-76bd-4ea3-88d5-1976abe031e1

Preconditions:
1) `git status --short` → empty, or only PROJECT_HANDOFF.md, PROJECT_LOG.md, NEXT_SESSION.md (end-of-session record edits not yet committed)
2) `git merge-base --is-ancestor b618d32 HEAD; echo $?` → `0`; `git rev-list --count --left-right origin/main...HEAD` → `0 0`
3) `test -x ~/.local/bin/claude-glm-5.4 && echo installed || echo missing` → tells whether this machine still needs the install
4) `grep -c 'claude-glm-5\.4' install.sh` → at least `1`

Run: If missing, offer to back up `~/.bashrc` and run `bash install.sh` with Reset (option 2) — or tell the user to run it in a plain terminal; then `type ccg` in a new shell → `claude-glm-5.4`. If installed, report nothing pending.

Follow-up (optional): GitHub Actions is disabled for the repo (`enabled=false`) so CI never runs — ask whether to re-enable it; the repo is PUBLIC though the user does not want others to have the installer — ask whether to make it private (HANDOFF §4).
```
