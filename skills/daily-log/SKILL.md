---
name: daily-log
description: Post BMW Lab daily-log entries to the GitHub Projects progress issue (the member's own, PREFS_DAILYLOG_ISSUE) using the bmw-ece-ntust/daily-log tool. First runs the daily-log-commit (git push) workflow for every lab-related local repo with pending changes, then posts. Seeds entries from long-term memory session records and commit history, restricted to orgs bmw-ece-ntust, bmw-ntust-internship, and raycg. Updates the existing daily-plan/daily-log comment for the day in place; creates a new day comment only when none exists. Catches up missing weekdays, logs today, records sick leave/holiday, reorders comments, generates a missing-days reminder, and attaches documentation evidence links. Keeps a member-written day comment verbatim and appends a Daily-Log section; every bullet names an outcome and links its line range at the 7-digit hash; previews the diff and checks updated_at before each write. Always ends with a LINE "Daily Progress" draft for the lab group, produced before any plan or minutes change. Trigger: /daily-log
---

# /daily-log

Publish daily-log entries to the lab progress issue using
https://github.com/bmw-ece-ntust/daily-log. This skill first **commits & pushes
all lab repos** (the `daily-log-commit` workflow, per repo), then posts the day's
entry — updating the existing daily-plan/log comment in place, or creating a new
one only when none exists.

## Safety: preview and confirm every write

The member's rule: *"Every time you want to update or post, always show it to me first
for review and confirmation."* This rule applies to every step below. No step overrides it.

1. **Show the exact content.** For a new comment, show the full body. For an edit, show
   a line diff of the old body against the new body. Name the target: the issue number
   and the comment ID or URL.
2. **Stop and wait for an explicit yes in chat.** Do not write before the yes. A yes from
   an earlier run, or for other content, does not count.
3. **A yes covers only the content shown.** If the content changes after the preview,
   show a new preview and wait for a new yes.
4. **No write is automatic.** A run started by `git push` Step 2 follows this rule. The
   push is not a yes for the daily-log post.

Writes in this skill: the commits and pushes of the Step 0 sweep, every `--apply` and
`--create` run, the reorder, and every new or edited day comment.

## Reconcile the skill after every correction

The member's rule: *"Whenever I correct or revise a skill's result, reconcile the
skill."* When the member corrects an entry, fix the entry (new preview, new yes). Then
write the correction into this SKILL.md in the source repo (`daily-log`), reinstall with
its `install.sh`, and show the diff. Commit the skill change only after the member's yes.

Rules of 2026/12/07 that touch this skill:
- **A done item belongs to the day it was finished.** Date it from the commit author
  date (Asia/Taipei) or the STM/LTM session that finished it, never from today.
- **The same item in other places is ticked by `/action-sync` Step 3b**: every copy in
  the daily-log, the weekly cards, the minutes and the execution plan, with the same
  evidence and done date. A partly done item stays open, and the member is asked.
- **The morning plan keeps the SOP template** (`/daily-plan`): no extra sections, no
  sub-bullets and no links before the evening log fills it.

## Before anything: define your cards

Every student keeps their own cards, and their numbers and formats differ. No skill uses
another student's card. Each student defines their cards once, in `~/.claude/identity.sh`:

| Card | Variable | What it holds |
| --- | --- | --- |
| Daily-log card | `PREFS_DAILYLOG_ISSUE` | The day's plan and daily-log, one comment per day |
| Thesis MoM card | `PREFS_THESIS_ISSUE`; `PREFS_PLAN_COMMENT` for the execution plan comment | The minutes of the thesis meetings, and the execution plan |
| Weekly Meeting card | `PREFS_WEEKLY_ISSUE`; `PREFS_WEEKLY_SHARED` (`yes` when several students write in it); `PREFS_WEEKLY_HEADER` (the first line of the member's section in a shared card) | The weekly report: the student's own card, or their section of a shared lab card |

Check the cards before any other step:

```bash
. ~/.claude/identity.sh
DAILYLOG="${PREFS_DAILYLOG_ISSUE:-}"; THESIS="${PREFS_THESIS_ISSUE:-}"
WEEKLY="${PREFS_WEEKLY_ISSUE:-${PREFS_BIWEEKLY_ISSUE:-}}"
for v in DAILYLOG THESIS WEEKLY; do
  eval "x=\$$v"; case "$x" in ""|*NNN*) echo "MISSING: $v card" ;; *) echo "$v = $x" ;; esac
done
```

If a card that this skill uses is missing, stop. Ask the member for it: the issue URL
and, for a Weekly Meeting card, whether it is shared and the first line of their section.
Show the exact lines for `~/.claude/identity.sh`, and write them only after a yes. Never
use another student's card as a default, and never guess a card from the issue list.

**The format comes from the member's own cards.** Before a write, read the member's
latest comments on that card, and copy their headings, checkbox style and carry-over
marks. The examples in this skill come from one student (Ian); they are not the rule
for every student.

Cards this skill uses: the Daily-log card. Step 2b and the LINE draft also read the
Thesis MoM card.

## Model — Sonnet 5 for the writing, then back (mandatory)

Writing a daily-log is structured-data cross-referencing plus short summary composition:
a routine-workflow task. Opus or Fable spend several times the tokens on it and do not
produce a better entry.

**Claude cannot change its own session model mid-session.** No tool, hook, or setting
does it, so "switch to Sonnet 5 and switch back afterwards" is not literally available
and any skill that claims to do it is lying. The equivalent that IS available, and is
REQUIRED here, is delegation:

- Run the token-heavy work — the Step 0 pending-work scan, and the Step 2 cross-reference
  and entry composition — inside the Sonnet-pinned `project-analyst` sub-agent, or an
  `Agent` call passing `model: "sonnet"`.
- Keep the draft -> confirm -> post loop in the MAIN session, so the human confirmation
  is preserved and nothing reaches the shared issue from a subagent.
- The session returns to its original model by construction, because it never left it.

This is mandatory, not a cost heuristic, and it applies to a single-day entry too: an
exception that depends on first judging an entry "trivial" is an exception that never
fires. If the session is already on Sonnet, do the work inline.

Tell the user once per invocation: *"daily-log composition is delegated to Sonnet 5; this
session stays on <model>."*

## Eligible orgs (hard restriction)

Only repos under **`bmw-ece-ntust`**, **`bmw-ntust-internship`**, and **`raycg`**
(plus slugs listed in `LAB_REPOS` in `lab.config`) count as daily-log progress.
Ignore activity in any other org/account. Set `env.yaml`'s configured orgs to
exactly these three.

Target issue: your own daily-log issue (`PREFS_DAILYLOG_ISSUE` in `~/.claude/identity.sh`; Ian's is `bmw-ece-ntust/progress-plan#366`). Auth: `gh` CLI.

## The day boundary is the clock, 00.00 – 23.59 (hard rule)

A daily-log day is the **calendar day in Asia/Taipei**, from `00.00` to `23.59`. It is
not "the working session", and it does not stretch to wherever the work happened to stop.

**A session that runs past midnight is split at midnight, not carried.** The part before
`24.00` is logged on the day it started; the part from `00.00` onward is logged on the
**next** day, as that day's first bullet. So a session from `21.50` to `00.14` produces
two bullets on two comments:

```markdown
# 2026/09/14
- [x] `21.50 - 23.59` : <what was done>

# 2026/09/15
- [x] `00.00 - 00.14` : <the continuation>
```

Never write an end time smaller than the start time, never write `24.30` or `25.00`, and
never leave the after-midnight part off the next day because it looks like a fragment.
The `+1d` end marker that `stm-window.sh` prints means exactly this split is needed — it
is a signal to the composer, not a value to publish.

The same rule decides which comment an interval belongs to when catching up several days
at once: sort by the interval's **start** clock time within its own calendar day.

## Step 0 — Commit & push all lab repos (daily-log-commit sweep)

Before posting, ensure every lab-related local repo has its work committed and
pushed, so the daily-log has commits + LTM records to cross-reference.

1. **Enumerate local repos** (clones under `~/Documents/GitHub` and any other
   known workspace roots):

   ```bash
   for d in "$HOME"/Documents/GitHub/*/.git; do
     r="${d%/.git}"
     url=$(git -C "$r" remote get-url origin 2>/dev/null) || continue
     echo "$r  $url"
   done
   ```

2. **Filter to lab-related repos**: keep a repo only if its `origin` owner is one
   of `bmw-ece-ntust`, `bmw-ntust-internship`, `raycg`, or its `owner/repo` slug
   is listed in `LAB_REPOS` in `lab.config`. Skip everything else silently.

3. **Detect pending work** per kept repo: uncommitted changes
   (`git status --porcelain`) or unpushed commits
   (`git log @{u}..HEAD --oneline`, treat a missing upstream as unpushed).

4. **Run the `daily-log-commit` skill workflow for each repo with pending work**
   (reconcile the 4 project files, commit in SOP `work duration:` format, push,
   write the LTM session record). Before any commit, show one list: each repo with
   pending work, its branch, its staged files and its full commit message. Commit and
   push only after the member's yes on that list. Repos with nothing pending are
   skipped — report them in one line. If a push fails (auth, diverged branch), report it
   and continue with the remaining repos; do not abort the sweep.

5. **Sweep the remote devices too.** Work done through VS Code Remote-SSH (for example
   on the lab DGX) sits in that device's clones, and steps 1–4 never see it. Scan every
   device in `PREFS_STM_REMOTES` with one read-only call (it also scans this machine):

   ```bash
   bash "$DAILY_LOG_HOME/scripts/pending-work.sh"          # TSV; --json for parsing
   ```

   Each row names the `device` (the ssh destination), `path`, `repo`, `branch`,
   `dirty`, `ahead` and `git_email`. For a remote row, run the same commit workflow
   on that device, with every command sent through `ssh <device> "cd <path> && ..."`:
   - Read the diff and the four project files over ssh, and follow that repo's own
     commit SOP (`paper-commit` for a LaTeX repo, `daily-log-commit` otherwise).
     Write an edited file back with `ssh <device> "cat > <path>/<file>" < <local tmp>`.
   - Put the remote repos in the same single preview list as the local ones, each
     labelled with its device. Commit and push only after the member's yes.
   - An empty `git_email` means a commit on that device fails. Stop for that repo and
     ask the member to set `git config --global user.name/user.email` there.
   - A large `dirty` count (hundreds of files) is usually generated output. Ask whether
     to commit it or add it to `.gitignore`; never stage it unasked.
   - A `WARNING remote device ... unreachable` line means that device was not swept.
     Say so before posting, because its work has no commit evidence yet.

Only after the sweep proceed to posting, so today's commits are visible to the
commit search.

## Step 1 — Ensure the tool is ready

This repo (`bmw-ece-ntust/daily-log`) **is** the tool; `install.sh` sets
`DAILY_LOG_HOME` and the venv. Just ensure it:

```bash
TOOL="${DAILY_LOG_HOME:-$HOME/Documents/GitHub/daily-log}"
[ -d "$TOOL/.git" ] || git clone https://github.com/bmw-ece-ntust/daily-log.git "$TOOL"
git -C "$TOOL" pull --ff-only 2>/dev/null || true
[ -d "$TOOL/.venv" ] || python3 -m venv "$TOOL/.venv"
"$TOOL/.venv/bin/pip" install -q -r "$TOOL/requirements.txt"
[ -f "$TOOL/env.yaml" ] || cp "$TOOL/env.example.yaml" "$TOOL/env.yaml"
```

Run tool commands from `$TOOL` with `"$TOOL/.venv/bin/python"`. Calendar features
need `$TOOL/env.local.yaml` (iCal URL); if missing and a calendar action is asked,
request the URL first.

## Step 2 — Cross-reference LTM + GitHub commits (accuracy)

Build each day's detail from two sources of truth, then attach evidence.

1. **LTM worklogs** give the accurate working hours + repos/branches per day (exact
   `start`/`end` from the session). Run via `bash "$LTM_HOME/scripts/pg-memory-conn.sh"` + psql:

   ```sql
   SELECT metadata->>'date' AS d, metadata->>'repo' AS repo, metadata->>'branch' AS branch,
          min(metadata->>'start') AS started, max(metadata->>'end') AS ended
   FROM memory
   WHERE type='worklog' AND metadata->>'user' = '<gh-user>'
     AND metadata->>'owner' IN ('bmw-ece-ntust','bmw-ntust-internship','raycg')
     AND metadata->>'date' >= '<since>'
   GROUP BY 1,2,3 ORDER BY d;
   ```
   (`session`/`activity` rows supplement days without a worklog; `session.doc_url` is a ready evidence link.)

   **Drain offline spools first (mandatory).** Cowork sessions spool to
   `llm-skill-ltm/.ltm-spool/cowork.jsonl` and stay invisible to this query until
   flushed — run `bash "$LTM_HOME/scripts/ltm-sync.sh"` (or at least `ltm-flush.sh`)
   before querying. `pg-memory-conn.sh` falls back to the cached connection string
   (`~/.claude/.pg-memory-conn`, then the termlog cache) when Vault is unreachable,
   so a Vault outage is not a reason to skip the LTM.

   **When the database is unreachable, use STM — it holds the same timestamps.**
   The worklog rows above are DERIVED from local session transcripts, so a Vault,
   tunnel, or Postgres outage does not actually destroy the times: they are still on
   this machine. Read them with no database, no credential, and no network:

   ```bash
   bash "$LTM_HOME/scripts/stm-window.sh" --since <day>
   ```

   **Faster STM entry point: check the top-level repo index first.** Scanning every
   `~/.claude/projects/*/*.jsonl` transcript to find which repos even had activity is
   wasted work when only the times are missing. `stm-index-ingest.sh` (a Stop/SessionEnd
   hook) appends one line per (date, owner, repo, machine) to
   `~/Documents/GitHub/.llm-stm.jsonl` on every session close — a durable, local-only
   backup independent of Postgres. Read it first to narrow which repos to ask about,
   then get that repo's exact times from `stm-window.sh`:

   ```bash
   bash "$LTM_HOME/scripts/llm-stm-index.sh" --since <day>            # which repos
   bash "$LTM_HOME/scripts/stm-window.sh" --repo <owner>/<repo> --since <day>  # that repo's times
   ```

   If the index file doesn't exist yet or is missing a day (e.g. a session predating the
   hook, or a machine where install.sh hasn't run since this was added), fall back to the
   full `stm-window.sh --since <day>` scan above — it is still the source of truth, the
   index is only a cache in front of it.

   **A row tagged with an `llm` other than `claude-code` did not happen in this Claude
   Code install** — it was backed up via `/stm-import` (e.g. ChatGPT, a different
   Claude.ai account). `stm-window.sh` has no transcript for it and will not find it;
   use the `start`/`end` printed directly on that index row instead, and attribute the
   bullet to that `llm`/`account` rather than silently folding it into Claude Code's own
   activity for the day.

   It prints `date, repo, branch, start, end, sessions, sources` — the same shape the
   query above returns — from `~/.claude/projects` transcripts plus every un-flushed
   spool (Cowork, Codex, and this machine's offline queue). An end marked `+1d` ran past
   midnight; `--sessions` gives per-session rows and `--json` machine-readable output.
   Prefer the LTM when it answers, and treat STM as the next rung, never as a shortcut
   past a drain that would have worked.

   **Work on other devices is in STM too — read every device, not only this one.**
   A device that is used through VS Code Remote-SSH (for example the lab DGX), or under
   a different Claude account, keeps its transcripts on that device only. Its sessions
   reach the LTM only when that device has a Vault login, so without one they are
   missing from every log written on another machine. `stm-window.sh` reads each device
   in `PREFS_STM_REMOTES` (`~/.claude/identity.sh`, space-separated ssh destinations)
   over SSH, merges the rows, and tags them `remote:<host>`; `--remote <host>` adds one
   for a single run. Every step:
   - Run `stm-window.sh` once per day range, even when the LTM answered, and compare
     its `remote:*` rows with the LTM rows. A remote session that the LTM lacks is
     missing work: log it from the STM times.
   - A `WARNING remote device '<host>' unreachable` line means that device's work is
     not in the result. Tell the member which device is missing before the preview,
     and never present the day as complete.
   - Name the device in the evidence footer when a bullet comes from a remote row.

   **`??:??` is a last resort, not a shortcut.** A placeholder time may be published
   only after all four sources fail for that interval: (1) LTM worklogs *after* the
   spool drain, (2) STM windows from `stm-window.sh`, (3) `termlog.command` windows
   (`min(ts)`/`max(ts)` per repo per day, converted to Asia/Taipei), (4) calendar
   events. A time that exists in any of these MUST be used; never post `??:??` when the
   LTM or STM can supply the value — a database outage is not a source failure,
   because STM is read without the database.

2. **GitHub commits** give the concrete deliverable + the SOP evidence link:

   ```bash
   gh api "repos/<owner>/<repo>/commits?author=<gh-user>&since=<dayT00:00>&until=<dayT23:59>" \
     --jq '.[] | .sha[0:7] + "  " + (.commit.message | split("\n")[0])'
   ```
   Use the 7-digit sha for the evidence link (`.../tree/<7hex>#<section>`).

   **How the link looks** (rule of 2026/12/23):
   - The link never shows a hash. The hash stays inside the address.
   - One result: the link is on the phrase that names the result.
   - Several results, or extra information: one indented bullet for each, with a brief
     action item and a link that shows the title of the section it opens.
   - A link to a `.md` section shows the heading title. For new work, the outcome in the
     bullet and the heading in the document use the same words (Prof. Ray). Write the
     heading first, then copy it into the bullet.

3. **Verify + compose** in the lab's default day template (`daily-log.md` Formatting
   Standards): one bullet per interval `` - [x] `HH.MM - HH.MM` : [<achieved
   target>](doc link) ``, linking the **study-notes documentation** at that commit
   (`.../tree/<7hex>#<section>`, resolved via the tool's `--link-to-files`). Never link
   the bare `/commit/<hash>`. Times come from the **worklog**; if a `start` is missing
   there, take the interval from `stm-window.sh`, then from the day's `termlog.command`
   window for that repo; only when no worklog, STM window, termlog, or calendar source
   covers it, write `??.?? - HH.MM` and flag for review.

   **Never turn the user's words into a clock time.** "After lunch", "this afternoon" or
   "in the morning" are not times. Run `stm-window.sh --repo <owner>/<repo> --since <day>
   --sessions` *before* drafting: on 2026/10/07, "started after lunch" was first drafted as
   `13.00`, and the transcript said `14.16`. A time the user states outright ("from 15.00")
   wins over STM. Clock times the user gave no source for, such as the bounds of a
   partial sick leave, are allowed in the draft only if the preview marks them as guessed
   (see *Partial sick leave* below).

   **Wording standard — concise, target-first.** The daily-log states *which target was
   achieved* in each interval; the linked study-notes carry the detail. Rules:
   - One line per interval: verb-first, past tense, **≤ 12 words** before the link
     (e.g. `Restructured the SOP into a checklist-first README`).
   - **One time range, one parent bullet.** Several outcomes in the same interval go
     under one parent bullet: the time range and a one-line summary of the work in that
     interval, then an indented checklist with one `- [x] [outcome](link)` per job. Never
     write two top-level bullets with the same time range (Ian, 2026/11/10). Several
     commits toward one target are still one job, not one line per commit; files and
     steps stay in the linked notes:
     ```markdown
     - [x] `16.54 - 22.32` : 10,000-replication campaign made ready to run on the server
       - [x] [Server setup, launcher and status scripts](<link>)
       - [x] [ns-3 scaling probe to choose WORKERS per machine](<link>)
     ```
   - **Never copy an earlier day.** Before you post, compare the draft with the member's
     earlier entries. Each day has at least one new `- [x]` result line, linked at that
     day's own commit hash. A line with the same words and the same link as an earlier
     day does not count (SOP `daily-log.md`, "Each day records its own progress"; the
     monthly KPI scores such a day 0). Never reuse an earlier day's link for a new
     result; a day with no new result keeps only its `- [ ] — pending: <reason>` lines.
   - **Link only the member's own work.** Each evidence link opens a commit the member
     authored or co-authored (`Co-authored-by`), or a comment or PR they wrote. Never
     log another member's commit as the member's progress; link the member's own part,
     or leave it out. Meeting minutes in `progress-plan` are the one shared exception.
   - **Distil, don't copy** commit messages: drop file lists, parentheticals,
     flag/tool names, and markers like `(parallel)` / `(N commits)` — overlapping time
     ranges already show concurrency.
   - **Short-Term Goal** = one plain line after `**Short-Term Goal**:`, the day's main
     target, ≤ 10 words.
   - **Collapse bulk commits** (e.g. a propagation across N repos) into one bullet, and
     **merge consecutive same-`[owner/repo]` intervals** into one bullet with an
     extended end time (the LTM keeps the detail; the daily-log is the summary).

   **Each bullet is an outcome, and its link opens that outcome.** The bullet text names
   the result as it appears in the work, not the activity: a paper section, paragraph,
   table or figure (`Sec. I-B Contributions: RA-UORA and the burst problem first, then
   the three contributions`), not `Worked on the introduction`. The link is pinned to the
   7-digit hash and lands on the result. For a `.md` file, that is the section anchor.
   For `.tex` and code, it is the changed line range:
   `https://github.com/<owner>/<repo>/blob/<7hex>/main.tex#L106-L126`. Read the range from
   the committed file (`grep -n` the `\subsection` / `\end{...}` bounds), not from the diff.
   The same rule applies to the pending items and the report summary.

   **Concise and precise (the member's rule, 10/08).** Each item is one line:
   `` `hh.mm - hh.mm` : <outcome in the paper, ≤ 12 words> ([mm/dd Prof. <Name>](<minutes link>)) ``.
   - **Outcome.** Name the section and what it will say or show. Leave out the reasoning:
     the minutes behind the link carry it.
   - **Reference.** A short one, for the meeting the target comes from:
     `([10/06 Prof. Gu](…))`, or `([10/07 minutes](…))` when no professor is named.
   - **Times.** Split a slot around lunch instead of covering it
     (`` `11.00 - 11.30`, `12.30 - 13.30` ``).
   - **Example.** Too long:
     `Sec. I-A3 Dynamic RA-RU Allocation and Transient Analysis finished: why reservation
     makes R_i vary, and why only a transient model captures it`. Right:
     `Sec. I-A3 dynamic RA-RU allocation finished ([10/06 Prof. Gu](…))`.
   - **LINE summary lines** follow the same rule, with the reference in brackets and no
     link: `Sec. 1.1: finish the dynamic RA-RU part (10/06 Prof. Gu)`.

   **Use the lab's default day template** (SOP `daily-log.md`, Formatting Standards).
   No `**Reviewed by**:` line and no AI marker: the member's yes on the preview is the
   review.

   ```markdown
   # yyyy/mm/dd

   **Short-Term Goal**: <the day's main output, one line>

   **Daily-Log**:
   - [x] `hh.mm - hh.mm` : [<outcome>](evidence link with 7-digit commit hash)
   - [x] `hh.mm - hh.mm` : <outcome> (no commit)
   - [x] `hh.mm - hh.mm` : <one-line summary of a long range with several jobs>
     - [x] [<job 1 outcome>](evidence link with 7-digit commit hash)
     - [x] [<job 2 outcome>](evidence link with 7-digit commit hash)
   - [x] `hh.mm - hh.mm` : <what was presented or decided>, [<Meeting title>](meeting-minutes link).
   - [ ] `hh.mm - hh.mm` : <target not reached> — pending: <reason>
   ```

   **Partial sick leave** is its own bullet, placed before the work bullets:
   ``- `09.00 - 12.00` : `SICK LEAVE` — <reason in the user's words>``. If the user did not
   give the bounds, take the start from the daily-plan's normal start and the end from the
   first STM session, and mark both as guessed in the preview.

   **Pending items** stay unchecked and name where the work went:
   `- [ ] <target outcome> — pending: moved to <mm/dd>`. If a reason is short and the user
   gave it, add it (`sick this morning`). Never tick an item the commits do not show.

   LTM-only intervals (no commit) are still logged, flagged as lacking documentation
   evidence; commit-only days are seeded by the tool. A Google Calendar meeting with no
   minutes yet is `[<meeting-title>](minutes documentation header link with 7-digit
   hash)` (placeholder), flagged for review.

4. **Update in place; create only if none.** Look up the day's existing comment
   on the issue before posting. **Match the date, not the heading.** The member may
   have opened the day with `# 2026/10/07` (10/07) as well as `### 2026/10/07`, and a
   heading-only match created a duplicate 09/29 comment. Search every page for the date
   string in the first line, at any heading level, and count the matches. Count the ids
   with `wc -l`, not `--jq` length: `--paginate` runs the jq filter once per page.

   ```bash
   gh api "repos/<owner>/<repo>/issues/<n>/comments?per_page=100" --paginate \
     --jq '.[] | select(.body | split("\n")[0] | test("2026/10/07")) | "\(.id) \(.user.login) \(.updated_at)"'
   ```

   Zero matches means create. One means update. Two or more means stop and ask the user.

   **A comment the member wrote is theirs.** If the day's comment holds the member's own
   text (`**Action Items**:`, notes, a plan), keep every line of it verbatim. There are
   only two kinds of change:
   - append the `**Daily-Log**:` section under their text;
   - append ` ([<7hex>](link))` to an item they already ticked and that a commit proves.

   Never reword, reorder, re-tick or untick their lines. Never "fix" their typos. The
   cases below apply to comments this tool created:
   - **Daily-plan comment exists** (posted in the morning via the `daily-plan`
     skill — targets as `- [ ]` checklist items with optional time ticks):
     **edit that comment in place** — convert each achieved target into its
     `hh.mm - hh.mm` duration bullet with an evidence link; keep unachieved
     targets as `- [ ]` with a ` — pending: <reason>` suffix (they roll into the
     next morning's plan).
   - **Daily-log comment exists**: update it in place — fill missing end times,
     add evidence links, append bullets for new sessions/commits not yet listed.
   - **No comment for the day**: create a new daily-log comment in the standard
     format.

   Never leave two comments for one day.

## Step 2b — Newest meeting transcript (every run)

Before the report, look for a meeting recording that has no minutes yet. Read-only.

1. List `*.vtt` and `*.txt` in `~/Downloads` and `~/Documents/Meeting-Transcripts/<yyyy>/`
   with a `yyyymmdd` file-name date inside the days being logged (else the last 7 days).
2. Read the Thesis Discussion issue's minutes headings and their `Recording:` lines
   (`PREFS_THESIS_ISSUE`; for the lab meeting, the year's Meeting Minutes issue).
3. A transcript whose file name no minutes name is **unprocessed**. Say so in one line
   (file, date, length) and offer `/meeting-minutes`. A day that has a Prof. bullet in
   the daily-log but no minutes comment is a gap, so list it too.
4. Never upload or post a transcript. Copying it into `~/Documents/Meeting-Transcripts/`
   is the only write, and only inside `/meeting-minutes`.
5. If nothing is newer than the last minutes, say "no new transcript" in one line.

A Teams link is not read here. The member exports the `.vtt` (Teams: meeting chat →
Recap → Transcript → Download) into `~/Downloads`; this step then finds it.

## Step 3 — Map the request to a command

If no `--since` date is given, ask (or infer the last logged day). ALWAYS dry-run,
show output, confirm, then re-run with the apply flag.

| Intent | Dry-run | Apply |
| --- | --- | --- |
| Catch up since DATE | `main.py --since DATE --ensure-comments --seed-from-commits --skip-if-no-activity` | add `--apply`, then `reorder-comments.py --since DATE --until today --apply` |
| Fill from commits only | same as above | add `--apply` |
| Fill from calendar only | `fill-from-calendar.py --since DATE` | add `--create` |
| Reorder chronologically | `reorder-comments.py --since DATE --until today` | add `--apply` (200+ comments — confirm explicitly) |
| Reminder | `main.py --generate-reminder reminder.md --since DATE` | read-only; then show it |
| Log today / specific day | compose entry, then post | — |

Single-day / sick leave / holiday: `# YYYY/MM/DD` heading for a new comment (keep the
member's own heading on an existing one), `HH.MM` dot ticks, evidence links. Sick leave =
`` `SICK LEAVE` ``; holiday = `` `HOLIDAY` ``. A part-day sick leave is a timed bullet;
see *Partial sick leave* in Step 2.

## Step 4 — Safety

Default to dry-run; never `--apply`/`--create` until the user has seen the dry-run
and confirmed. Reorder deletes+recreates 200+ comments — require explicit
confirmation. After applying, show `reminder.md` (remaining gaps, bullets missing
evidence).

**A hand-composed entry follows the same rule.** For an entry composed in the session
rather than by `main.py`:

1. **Preview.** Show the exact change in chat as a `diff` against the live comment, and
   wait for a yes. A summary of the change is not a preview.
2. **Edit precisely.** Build the new body from the freshly fetched one with targeted,
   unique edits (a Python `str.replace` that asserts exactly one match). Never use a
   global `sed`: one overwrote six historical `[this commit]` placeholders.
3. **Check for edits made meanwhile.** Read `updated_at` while drafting. Read it again
   just before writing, and write only if it has not changed. The member and other
   sessions edit these comments during the day.
4. **Write the body from a file.**
   `gh api --method PATCH repos/<owner>/<repo>/issues/comments/<id> -F body=@<file>`.
   Use `-F`, never `-f`: `-f body=@file` once posted the literal path as the comment.
   Print the returned `html_url`.

**Scope: this skill writes the daily-log issue only.** Ticks and moved deadlines in
the minutes and execution plan on the Thesis MoM card, and in the member's report on the
Weekly Meeting card, belong to `/action-sync`. Run it after the daily-log
and the report, and preview each of its changes the same way.

**Every push ends in `/action-sync`.** This includes a push this skill makes, and a push
the member asked for by choosing "Commit + push" in a question. The `git push` hook
covers only the typed words. `/action-sync` owns the `**Pending Action Items**` section
at the end of the day's comment, which is the member's daily list of open minutes items.
When editing the comment, keep that section verbatim; the next sync rebuilds it.

## Step 5 — Daily report for the lab chat

**Every daily-log run ends with a LINE draft**, without being asked. The member reports
to the lab LINE group after each daily plan, daily log and meeting. `/daily-plan` and
`/meeting-minutes` write the other two kinds. Produce it **first**: before any change to
the plan, minutes or weekly comment. Commit, push and the daily-log post come before it
only so that its links resolve.

The Daily Progress is due by **15.00**, two hours before the evening meeting (09/29
minutes). On 10/06 it was posted at 16.48 and on 10/07 at 17.33. When the draft is
ready after 15.00, say so.

**The rules every LINE draft follows**, taken from the member's own messages in the lab
group (10/02 to 10/07):
- **Header.** The first line is `yyyy/mm/dd: <Kind>`, where the kind is `Daily Plan`,
  `Daily Progress` or `Meeting with Prof. <Name>`.
- **Link.** Then a blank line and the GitHub comment the message is about: the day's
  comment on the Daily-log card for a plan or progress, the minutes comment on the Thesis
  MoM card for a meeting.
- **Summary.** Then `Summary:` and numbered lines: 1 to 4 for a Daily Plan. A Daily
  Progress lists every finished action item of the day (Ian, 2026/12/24).
- **Results.** Only a Daily Progress adds `Results:` with the Overleaf link.
- **Paper text, not activity.** Each line names paper text: the section, paragraph or
  table, in the member's own numbering (`Sec. 1.1 Related Work`, `Sec. 1.2
  Contributions`). Prof. Ray told the group on 10/02: *"Read paper is NOT your goal.
  Stick your goal on the paper."* So "Read X" is never a summary line. What reading
  produced, such as a row of the comparison table or a sentence of Section I, is.
- **Draft only.** Give one fenced block, ready to paste, and never send it. The member
  posts it. A mention such as `@Pengwenlong Gu` cannot be made from the text; tell the
  member to tag the professor in LINE.


The format is fixed. Copy last time's message if the member pasted it.

```
yyyy/mm/dd: Daily Progress

<html_url of the day's daily-log comment>

Summary:
1. <outcome, as in the daily-log, ≤ 15 words>
2. <pending target>: pending (<reason in the member's words>)

Results:
<results link>
```

- **Summary.** One numbered line per finished action item of the daily-log, then the
  pending items. Leave none out: the member's rule (Ian, 2026/12/24) is *"listing all the
  finished action items"*. Use the member's naming. Ian
  writes `Sec. 1.1` / `Sec. 1.2`. A pending item states only the reason the member gave;
  never invent one.
- **Results.** For a paper project, use the Overleaf project URL recorded in the repo
  (`CLAUDE.md` / `CONTEXT.md`; Clare: `https://www.overleaf.com/project/64aa34563a0435de5b24ae6b`).
  Otherwise, use the main evidence link.
- **Overleaf check.** Overleaf shows only what it has pulled. After a push, tell the
  member to run *Menu → GitHub → Pull GitHub changes* before sending. If the work is
  still uncommitted, say so: the link would show yesterday's text.

Give the message as a single fenced block, ready to paste. **Do not send it anywhere.**
The member posts it.

## Reference

- Tool: https://github.com/bmw-ece-ntust/daily-log
- SOP: https://github.com/bmw-ece-ntust/SOP/blob/master/daily-log.md#auto-daily-log
- Issue: the member's own, `PREFS_DAILYLOG_ISSUE` (Ian's: bmw-ece-ntust/progress-plan#366)
