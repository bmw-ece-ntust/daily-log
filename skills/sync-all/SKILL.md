---
name: sync-all
description: One command that brings the member's whole record up to date, from any device and any client (Claude Code or the VS Code Claude extension, on the Mac or on a lab server through Remote-SSH). It finds every device's work since that device's last sync, commits and pushes the pending work on every device, posts the daily-log for every day since the last sync, ticks the completed action items, updates the plan, and gives the LINE draft. Reads device-local session history only, never account-level history, because the Claude account can be shared. Every write is previewed and waits for the member's yes. Trigger: /sync-all, "sync all", "sync my progress", "update all my progress".
---

# /sync-all

The member works in Claude Code and in the VS Code Claude extension, on more than one
device: the Mac, and lab servers such as the DGX through VS Code Remote-SSH. Each device
keeps its own session history (STM) and its own clones. `/sync-all` runs on any of them
and covers all of them. It runs the existing skills in a fixed order; it does not
replace them, and each step follows that skill's rules.

## Safety: preview and confirm every write

The member's rule: *"Every time you want to update or post, always show it to me first
for review and confirmation."* Each write step below shows its exact content (a diff for
an edit), names the target, and waits for an explicit yes in chat. A yes covers only
the content shown. A yes for one step is not a yes for the next. A step the member
declines is skipped; the run continues with the next step and reports the skip.

## Whose work: device-local sources only (hard rule)

The member shares the Claude account with another person, so anything stored per
account mixes two people's work. The member's devices are their own. Therefore:

- Read only the member's devices: this machine and `PREFS_STM_REMOTES` in
  `~/.claude/identity.sh`. Never add a device the member did not list.
- Read only device-local sources: transcripts under `~/.claude/projects`, the lab
  clones under `~/Documents/GitHub`, and the LTM rows that carry the member's
  GitHub login.
- Never read account-level sources: claude.ai chat history, Claude Code web or cloud
  sessions, sessions listed under the account by agent or session tools, or memory
  synced to the account. Work done there is not evidence for this log.
- Count a commit only when its author is the member (`gh api user --jq .login`, or
  the member's git email).

## Model

Follow `/daily-log` "Model": the scans and the composition go to a Sonnet sub-agent.
The previews, the yes, and every write stay in the main session.

## Step 0 — Cards and devices

1. Check the cards as `/daily-log` "Before anything: define your cards" says. A
   missing card stops the run.
2. Find the last day already logged on the Daily-log card (the newest `### yyyy/mm/dd`
   or `# yyyy/mm/dd` day comment with a Daily-Log section). The day after it is the
   start for a device that has never been synced.
3. Take the scope, and note the time you ran it (Asia/Taipei, ISO-8601). Step 6 marks
   the devices with this time, so work that happens during the run is picked up by
   the next sync:

   ```bash
   bash "$DAILY_LOG_HOME/scripts/sync-state.sh" scope --default-since <day after last logged day>
   ```

   It prints, per device, whether it is reachable and when it was last synced; every
   session that ended after that device's last sync (clipped at the mark); and every
   lab repo with uncommitted or unpushed work. `--json` gives the same for parsing.
4. Show the member this scope in a short table. Name every UNREACHABLE device and
   say that its work is not in this sync. A device used through Remote-SSH from the
   Mac is reachable from the Mac; the Mac is reachable from a server only when its
   Remote Login is on and the server's key is in its `authorized_keys`.

## Step 1 — Push the work on every device

Run `/daily-log` Step 0 items 1–5 on the PENDING WORK rows: the local repos directly,
the remote repos over ssh. One preview list for all devices, each repo labelled with
its device, branch, files and full commit message (that repo's own commit SOP:
`paper-commit` for a LaTeX repo, `daily-log-commit` otherwise). Commit and push after
the yes. Stop for a repo on a device with no git email, and ask about a repo with
hundreds of changed files (usually generated output).

## Step 2 — The daily-log for every day since the last sync

Run `/daily-log` Steps 1–4 for each day that has a session in the scope, oldest first.
- Times come from the scope's sessions (STM, every device), checked against the LTM
  and the member's commits as `/daily-log` Step 2 says. A day split at midnight is two
  days (the day boundary rule).
- A day that already has a comment is updated in place; lines already there (same
  time range and repo) are not added again.
- When a bullet comes from another device, name the device in the evidence footer.
- Send every day in one preview, then one batch (`scripts/gh-batch-comments.sh`, as
  the audit does) after the yes.

## Step 3 — The LINE draft

Run `/daily-log` Step 5 now, before any plan or minutes change, for the newest day
logged.

## Step 4 — Ticks

Run `/action-sync` with the commits pushed since the oldest last-sync mark in the
scope (Steps 0–4, 3b and 8b): tick every copy of each completed item with its
7-digit-hash evidence, on the member's own cards. One preview, then the yes.

## Step 5 — Planning

1. Run `/action-sync` Step 7 (time check) and, when the member changed a priority in
   this run, Step 6 (re-plan).
2. When the next working day has no plan comment yet, offer a `/daily-plan` draft
   built from the open items due soonest. Post it only when the member asks for it,
   and then follow `/daily-plan`.

## Step 6 — Mark the synced devices

Mark a device only when its sessions in the scope are now in the daily-log (posted in
Step 2, or already there). A device whose day the member declined, or that was
unreachable, is not marked, so the next sync covers it again:

```bash
bash "$DAILY_LOG_HOME/scripts/sync-state.sh" mark --at <scope time from Step 0> local <ssh destination>...
```

## Step 7 — Report

In chat, in a few lines: devices synced and devices skipped (with the reason); commits
pushed (repo, 7-digit hash); days logged (comment links); items ticked; plan changes;
anything declined or failed. Then the LINE draft from Step 3 if it has not been shown.

## Reconcile the skill after every correction

When the member corrects a result of this skill, fix the result (new preview, new
yes), then write the correction into this SKILL.md in `bmw-ece-ntust/daily-log`,
reinstall with `install.sh`, and show the diff. Commit the skill change after the yes.
