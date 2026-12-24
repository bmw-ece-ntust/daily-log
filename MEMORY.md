# MEMORY.md — daily-log

Dated session log of decisions, patterns, and gotchas. Append-only; never edit past entries.

---

### 2026/09/15 — [this commit] "Write down the daily-log day boundary"

**Duration**:
- 2026/09/15_17:30 - 17:45 (0.3h): added the clock-day rule to the daily-log skill and the matching conformance check to daily-log-audit.

**Summary**: The day boundary was assumed but never stated, so a session running past
midnight had no defined home and could be published as one bullet whose end time preceded
its start. The rule is now explicit: a daily-log day is the clock day in Asia/Taipei,
`00.00` to `23.59`; work crossing midnight is **split at midnight**, the earlier part
staying on the day it started and the remainder becoming the next day's first bullet.
`stm-window.sh`'s `+1d` end marker is named as the signal to split rather than a value to
publish. `daily-log-audit` gained the matching check — an end before its start, a `24.xx`
tick, or a missing after-midnight remainder — so past days get caught and rewritten. The
rule was exercised the same day: a 2026/09/14 session ran to 00:14, and its tail was logged
as 2026/09/15's first bullet.

### 2026/09/08 — "Batch GitHub writes, and pin daily-log composition to Sonnet 5"

**Duration**: 2026/09/08_01:20 - 02:14 (0.9h)

**Summary**: Backfilling 14 missing days meant 14 REST round trips, because the REST API
has no bulk comment endpoint: slow, rate-limit-hungry, and non-atomic, so a failure
halfway leaves the issue half-updated with no record of where it stopped. New
`scripts/gh-batch-comments.sh` puts every create and edit into ONE GraphQL document using
aliased `addComment`/`updateIssueComment` mutations, resolves node ids up front, and
escapes bodies with `json.dumps` (GraphQL and JSON share the escaping rules, and
daily-log bodies are full of quotes, newlines and emoji). `--dry-run` prints the document
before anything is sent. Used it to correct three entries in one request. Also pinned
daily-log composition to Sonnet 5: Claude cannot change its own session model
mid-session, so the rule is stated as delegation to the Sonnet-pinned `project-analyst`
sub-agent with the draft/confirm/post loop kept in the main session — the session returns
to its original model because it never left it. Made mandatory rather than advisory,
since the old wording let a "trivial single-day entry" be composed inline and that
exception never failed to apply. Found that the repo's skill sources had drifted behind
the installed `~/.claude/skills/` copies, so a reinstall would have reverted the model
section; resynced.


### 2026/07/18

- **Tightened the four skill-frontmatter `description` fields** (`daily-log`,
  `daily-log-commit`, `daily-plan`, `daily-log-audit`) — shorter, lead with the trigger
  phrase and explicit alternate trigger wording ("audit / verify / fix my daily log",
  "post my daily log", "plan my day"), dropped restated detail that duplicates the body.
- **`scripts/fetch-auto-daily-log.sh` is now skill-first.** If
  `~/.claude/skills/daily-log-commit/SKILL.md` is installed, the hook prints a 4-line
  pointer at it (Step 1: reconcile/commit/push via the skill using the injected session
  timing; Step 2: run `/daily-log` after the push succeeds) instead of inlining the full
  SOP prompt. The legacy fetch-SOP-or-local-fallback path is kept as the fallback for
  machines without the skill installed.
- **Session-timing gotcha (repeat).** LTM Postgres was unreachable this session (Vault
  AppRole credentials not found in the local keychain), so the exact session start could
  not be recalled. Logged with `??:??` start per the SOP's own missing-start convention;
  end time taken from file mtime (19:13, matches the single day these files were touched).

### 2026/07/08

- **`scripts/fetch-auto-daily-log.sh` now chains a Step 2 reminder after the Step 1
  commit prompt.** Once the injected content (fetched SOP section or the local
  `auto-daily-log.md` fallback) is printed, the hook appends a second block telling the
  agent/user to run `/daily-log` after the push succeeds, so the lab progress-plan
  comment gets posted in the same breath as the commit+push. Fires regardless of
  whether Step 1's content came from GitHub or the offline fallback; the appended block
  self-notes that `/daily-log` no-ops outside the lab orgs, so non-lab repos are
  unaffected.
- **Doc drift fix.** `CONTEXT.md` and `CLAUDE.md` still said "the three daily-log
  skills" / listed only `daily-log`, `daily-log-commit`, `verify-daily-log` in the
  skill-group summary, even though `daily-plan` was added in the prior commit
  (`17b4656`). Updated both to the four-skill roster and reworded the
  `fetch-auto-daily-log.sh` file-map rows to mention the new Step 2 behavior.
  `TODO.md`'s "mention the three skills" README item was similarly reworded to "all
  four skills."

### 2026/06/29

- **MySQL → PostgreSQL LTM migration finished across the docs.** `CLAUDE.md`,
  `.github/copilot-instructions.md`, `lab-automation/global-claude.md`, and
  `lab-automation/global-copilot.md` now describe the per-user PostgreSQL store managed
  by `llm-skill-ltm` (SSH tunnel, `memory` skill in `~/.claude/skills`, SessionStart
  activity hook). All references to the retired `mysql-memory` MCP and the direct
  `140.118.122.119:3306` connection were removed. The session-start recall query is now
  `SELECT … FROM memory WHERE metadata->>'owner' = … AND metadata->>'repo' = …`.
- **`[owner/repo]` bullet tags are now first-class in the markdown contract.** In
  `dailylog_md.py`, `BULLET_RE` gained an optional `(?P<tag>…\[…\])?` group between the
  backticked time and the colon. `patch_daily_logs` preserves an existing tag, else fills
  it from the commit's `repo_full_name`; `append_unmatched_commits` and
  `render_new_day_from_commits` emit the tag too. Pattern: one bullet = one session on one
  project; overlapping time ranges across different tags are allowed (agentic concurrency).
- **`setup-memory.sh` no longer provisions MySQL/MCP.** It now writes prefs + base
  settings only (`~/.claude/CLAUDE.md`, `~/CLAUDE.md` home-tree fallback,
  `~/.copilot/instructions.md`, `~/.claude/settings.json` with the `mysql-memory` MCP entry
  stripped) and delegates the LTM install to `llm-skill-ltm`. Honors `LAB_DEPLOY_SKIP_LTM=1`
  and `LAB_PREFS_FILE` so the new one-touch `deploy-lab-llm.sh` orchestrator can drive it.
- **Gotcha — Claude user-global memory lives at `~/.claude/CLAUDE.md`, not `~/CLAUDE.md`.**
  `setup-memory.sh` writes both: `~/.claude/CLAUDE.md` (cwd-independent, Cowork-safe) plus
  `~/CLAUDE.md` as a home-tree directory-walk fallback.
- **Repo rename `auto-daily-log` → `daily-log` reflected in docs.** CLAUDE.md header +
  layout root updated; this repo is now the home for the daily-log skill group
  (`skills/`, `scripts/`, `install.sh`).
- **Decision — gitignore `.claude/settings.json`.** It is local machine state (held a
  stale absolute path to the old `auto-daily-log` project memory dir), so it joins
  `settings.local.json` in `.gitignore` rather than being committed.
- **Session-timing gotcha.** This transcript only contained today's reconcile session
  (first user message 16:12), but the underlying work was authored 2026/06/24–06/27 per
  file mtimes. Logged the work as a multi-day range accordingly.

### 2026/06/30

- **Synced `scripts/auto-daily-log.md` to the SOP reconcile prompt.** Added the
  "Check the knowledge graph first (graphify)" step so the reconcile syncs the file list
  and architecture from `graphify-out/` before reading files wholesale; kept the per-day
  `work duration` block.
- **Fixed stale `metadata->>'org'` → `metadata->>'owner'`** in the worklog SQL of both the
  `daily-log` and `verify-daily-log` skills. After the owner/repo split the old key matched
  nothing, so the hours query returned empty.
- **Recomposed both skills to the per-`[owner/repo]` task-block format** (`daily-log.md`
  Formatting Standards): one block per repo carrying the 7-digit short-hash commit link as
  evidence, with hour-grouped `HH.MM - HH.MM: <activity>` bullets under it; `??:?? - HH.MM`
  for an unknown start; calendar-meeting-without-minutes placeholder. Added graphify-first
  as step 0 of `daily-log-commit`. Recomputed `.sop-hash` (`b2b3a1bd018495ab`).

### 2026/10/02 — [323b75f] "Hook Step 3 (action-sync) into git push; make the daily-log issue per student"
**Duration**:
- 2026/10/02_08:17 - 09:43 (1.4h): added the action-sync Step 3 to the push hook, kept plan events out of the calendar importer, removed the hardcoded issue 366 from the example config, config loader, skills and README
**Summary**: Wired `/action-sync` (built in llm-core) into the push flow as Step 3 of `fetch-auto-daily-log.sh`, printed only when the skill is installed. Because action-sync writes execution-plan blocks into Google Calendar, `fill-from-calendar.py` now carries each event's description and drops events tagged `action-sync:`, so planned blocks are never logged as meetings. `/daily-plan` now reads the execution plan as a source of today's targets and hands a priority change to `/action-sync` Step 6. Decision: the daily-log issue is per student. `env.example.yaml` no longer ships Ian's issue 366, and `load_config` raises a clear error on an empty `issue_number`, so a copied example fails loudly instead of posting into another student's log. Gotcha: this makes every existing copy of the example config invalid until the owner fills in the issue number; `env.yaml` files already in use are unaffected.

### 2026/10/07 — [e91b8d1] "Teach /daily-log the 10/07 lessons: member comments, outcome links, the LINE report"
**Duration**:
- 2026/10/07_17:49 - 18:16 (0.5h): reviewed the 10/07 Clare paper session and rewrote the daily-log skill's posting rules from it.
**Summary**: The 10/07 session exposed gaps in `skills/daily-log/SKILL.md`, and this commit closes them. A start time was guessed from "after lunch" (13.00, while STM said 14.16). The day comment opened with `# 2026/10/07`, which the `### yyyy/mm/dd` lookup would have missed; the same heading-only lookup had already caused the duplicate 09/29 comment. Nothing said how to treat a comment the member wrote. The LINE report the member wanted first was not part of the skill. The skill now reads STM before drafting. It finds the day's comment by date at any heading level and stops on two or more matches. It keeps a member's comment verbatim, appending only a `**Daily-Log**:` section and commit links on items they already ticked. Every bullet names an outcome and links to its line range at the 7-digit hash, and part-day sick leave and pending items have fixed shapes. Every write is previewed as a diff, checked against `updated_at`, and posted with `-F body=@file`. The skill writes #366 only and leaves #489 and #479 to `/action-sync`. A new Step 5 produces the LINE "Daily Progress" report with the Overleaf pull reminder. Gotchas: `-f body=@file` posts the literal path, and a global `sed` once overwrote six historical placeholders. The copies in `llm-config-continue` and `llm-config-cursor` already differed from this one and were not updated.

### 2026/10/08 — [3ce24b8] "Add LINE drafts, concise items, pending list and verbatim member comments to the daily skills"
**Duration**:
- 2026/10/07_17:49 - 2026/10/08_11:05: rewrote the daily-log and daily-plan skills from the 10/07-10/08 sessions.
**Summary**: /daily-log now reads STM before drafting times, finds the day comment by date at any heading level, keeps a member-written comment verbatim and previews every write. Both skills end with a LINE draft in the lab group's fixed format, and items are one short outcome line with a meeting reference. The pending-action list is owned by /action-sync.

### 2026/11/30 — [f4b8f2a] "Use the default day template in the daily skills"
**Duration**:
- 2026/11/25_15:41 - 16:04 (0.4h): Rewrote the daily-log, daily-log-audit and daily-plan skills for the new day template.
**Summary**: This commit moves the three daily skills to the lab's default day template. An entry now has a level-one date heading, a Short-Term Goal line, a Daily-Log heading and checkbox bullets with hh.mm ranges. It has no Reviewed by line, AI marker or Upcoming targets line. Jobs that share one time range sit under one parent bullet.

### 2026/12/07 — [this commit] "Add the preview, reconcile and own-cards rules to the daily skills"
**Duration**:
- 2026/12/07_09:43 - 10:16 (0.6h): Added the preview-and-confirm rule to the four daily skills and the git push hook, aligned daily-plan with the SOP template, and made the skills read the member's own cards.
**Summary**: Ian required that every GitHub post or edit is shown and confirmed first, so the four daily skills and the git push hook prompt now say so, and the push is no longer a yes for the daily-log post or the action-sync ticks. The /daily-log sweep of other repos waits for a yes on each commit message. daily-plan copies the SOP template exactly: no extra sections, links or invented time ticks at plan time. Each skill now checks the member's own Daily-log, Thesis MoM and Weekly Meeting cards first, and stops when one is missing. A correction of a skill's result is written back into the skill.

### 2026/12/09 — [this commit] "Sweep and log the work on remote devices"
**Duration**:
- 2026/12/09_13:51 - 14:40 (0.8h): Added scripts/pending-work.sh and the remote-device steps to the daily-log and daily-log-audit skills.
**Summary**: Work done through VS Code Remote-SSH (the lab DGX) stays in that device's clones and transcripts, so /daily-log on the Mac never committed it or logged its hours. scripts/pending-work.sh lists the lab repos with uncommitted or unpushed work on this machine and on every device in PREFS_STM_REMOTES; it sends itself through `ssh host bash -s`, so the remote needs nothing installed. Step 0 now sweeps those repos over ssh in the same preview list, and Step 2 and the audit read the remote session windows from stm-window.sh. Gotcha: a device without git user.email cannot commit, and a repo with hundreds of dirty files is usually generated output; the sweep stops and asks for both.

### 2026/12/09 — [this commit] "Add the sync-all skill"
**Duration**:
- 2026/12/09_16:39 - 16:51 (0.2h): Wrote the sync-all skill and scripts/sync-state.sh.
**Summary**: /sync-all brings the whole record up to date from any device or client. It pushes the pending work on every device, posts the daily-log for every day since each device's last sync, ticks the action items, updates the plan and gives the LINE draft. scripts/sync-state.sh keeps the last-sync mark per device in ~/.claude/sync-all.last, so an unreachable device keeps its old mark. The skill reads device-local session history only, because the Claude account can be shared. install.sh and skills/catalog.md list the new skill.

### 2026/12/23 — [this commit] "Name each evidence link by its result"
**Duration**:
- 2026/12/23_07:58 - 08:23 (0.1h): Added the link rule to the daily-log skill.
**Summary**: Ian said that a link that shows only a hash confuses the reader, and Prof. Ray wants the document heading and the action item to use the same words. The daily-log skill now says how a link looks: no visible hash, one result linked on its phrase, and one indented bullet per result when there are several, with the title of the section it opens. The same rule is in `/action-sync`, `/meeting-minutes` and the SOP `daily-log.md`.

### 2026/12/24 — [this commit] "List every finished action item in the LINE Daily Progress"
**Duration**:
- 2026/12/24_00:01 - 00:02 (0.1h): Changed the summary rule of the LINE Daily Progress and installed the skill.
**Summary**: Ian wants the Daily Progress post to list all the finished action items of the day, then the pending ones. The limit of 1 to 4 lines now applies only to the Daily Plan.
