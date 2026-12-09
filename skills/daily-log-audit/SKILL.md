---
name: daily-log-audit
description: Full-history audit of the GitHub daily-log (the member's own issue, PREFS_DAILYLOG_ISSUE) against the current SOP format — mechanical conformance checks, rewrite failing days in place, fill missing days (pass --since for a quick gap-check). Trigger: /daily-log-audit, "audit / verify / fix my daily log".
---

## Model — Sonnet 5 for the writing (mandatory)

Same rule as `daily-log`: delegate the composition to the Sonnet-pinned
`project-analyst` sub-agent (or an `Agent` call with `model: "sonnet"`) and keep the
confirm-and-post loop in the main session. Claude cannot switch its own session model,
so delegation is how "run this on Sonnet 5, then carry on as before" is actually done.
See `skills/daily-log/SKILL.md` for the full statement.


# /daily-log-audit

## Safety: preview and confirm every write

The member's rule: *"Every time you want to update or post, always show it to me first
for review and confirmation."* This rule applies to every step below. No step overrides it.

1. **Show the exact content.** For a new comment, show the full body. For an edit, show
   a line diff of the old body against the new body. Name the target: the issue number
   and the comment ID or URL.
2. **Stop and wait for an explicit yes in chat.** Do not write before the yes. A yes from
   an earlier run, or for other content, does not count.
3. **A yes covers only the content shown.** If the content changes after the preview,
   show a new preview and wait for a new yes. A yes on one batch does not cover the next.
4. **No write is automatic.** A one-character fix follows this rule too.

Writes in this skill: each `REWRITE` edit (PATCH), each `MISSING` day (new comment), and
the reorder (`reorder-comments.py --apply`).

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

Cards this skill uses: the Daily-log card.

Audits the **entire daily-log history** against the current SOP
[Formatting Standards](https://github.com/bmw-ece-ntust/SOP/blob/master/daily-log.md#formatting-standards)
and repairs it: old entries written under earlier formats are rewritten in place,
missing days are filled. Where `verify-daily-log` only *filled gaps* since a date,
this skill also *re-formats what already exists* — run it after the SOP format
changes, or to bring the whole log to one consistent standard.

Lab orgs only (`bmw-ece-ntust`, `bmw-ntust-internship`, `raycg`).
Issue: your own daily-log issue (`PREFS_DAILYLOG_ISSUE` in `~/.claude/identity.sh`; Ian's is `bmw-ece-ntust/progress-plan#366`). Timezone: Asia/Taipei (GMT+8).

## Day boundary (conformance check)

Every interval must sit inside its own comment's calendar day, `00.00` – `23.59`
(Asia/Taipei). Flag and rewrite:

- an end time earlier than its start (a session carried across midnight in one bullet),
- any tick of `24.xx` or later,
- a session whose after-midnight remainder is missing from the next day's comment.

The fix is to split the interval at midnight and move the remainder to the next day as
that day's first bullet. See the day-boundary section of the `daily-log` skill.

## Scope

- **Default (full audit)**: from the **beginning of the LTM** to today. The epoch is
  the earliest LTM row:

  ```sql
  SELECT min(metadata->>'date') FROM memory
  WHERE type IN ('worklog','activity') AND metadata->>'user' = '<gh-user>'
    AND metadata->>'owner' IN ('bmw-ece-ntust','bmw-ntust-internship','raycg');
  ```

  If the log has comments older than the LTM epoch, extend the scope back to the
  oldest `### yyyy/mm/dd` comment — those days get format-checked too (times taken
  as-written, since no LTM exists to verify them against).
- **`--since <date>`**: audit only from that date (this is the old
  `verify-daily-log` behaviour plus conformance rewriting).

## Token-efficient workflow (mechanical triage, LLM only for failures)

Conformance is decided by cheap local checks over data fetched once; the LLM
composes text only for days that fail. Cost scales with the number of bad days,
not the length of the history.

### 1. Gather — no LLM

- **All day comments, one fetch** (paginate; cache to a scratch file):

  ```bash
  gh api "repos/bmw-ece-ntust/progress-plan/issues/${PREFS_DAILYLOG_ISSUE##*#}/comments" --paginate \
    --jq '.[] | {id: .id, url: .html_url, body: .body}'
  ```

- **LTM truth per day** (working intervals + repos), one query over the whole scope:

  ```sql
  SELECT metadata->>'date', metadata->>'owner' || '/' || (metadata->>'repo'),
         min(metadata->>'start'), max(metadata->>'end')
  FROM memory WHERE type='worklog' AND metadata->>'user' = '<gh-user>'
    AND metadata->>'owner' IN ('bmw-ece-ntust','bmw-ntust-internship','raycg')
    AND metadata->>'date' >= '<epoch>' GROUP BY 1,2 ORDER BY 1;
  ```

  (`activity` rows supplement days with no worklog; `session.doc_url` supplies
  ready evidence links.)

- **STM truth from every device**, run once over the same scope:
  `bash "$LTM_HOME/scripts/stm-window.sh" --since <epoch>`. It reads this machine
  and every device in `PREFS_STM_REMOTES` over SSH, and tags a remote row
  `remote:<host>`. A device without a Vault login never writes to the LTM, so a
  repo-day that only STM shows is `MISSING`, not `OK`. A `WARNING remote device`
  line means the audit is incomplete for that device: say so in the report.

- **Commit-side evidence**: the tool's reminder covers missing days + missing links:
  `"$TOOL/.venv/bin/python" main.py --generate-reminder reminder.md --since <epoch>`.

### 2. Triage every day — no LLM

Classify each day in scope by mechanical checks (regex over the cached comment
bodies; a small scratch script, not per-day LLM calls):

| Status | Meaning |
| --- | --- |
| `OK` | Comment exists, all conformance checks pass, times match LTM |
| `REWRITE` | Comment exists but fails ≥ 1 conformance check |
| `MISSING` | LTM/commits show work but no comment (the old verify gap) |
| `SKIP` | No work, or `SICK LEAVE` / `HOLIDAY` / `ABSENT` marker present |

**Conformance checks (current SOP):**

1. Heading `# yyyy/mm/dd`; exactly **one comment per day**; no `**Reviewed by**:` line,
   no `🤖 AI-generated` marker, no `<Upcoming targets>` line.
2. `**Short-Term Goal**:` = one plain line on the same line, ≤ 10 words.
3. `**Daily-Log**:` heading; every bullet is a checkbox
   `` - [x] `HH.MM - HH.MM` : [<achieved target>](link) `` (period, not colon) —
   outcome-first, ≤ 12 words before the link.
4. Evidence links point at **study-notes documentation at the commit**
   (`.../tree/<7hex>#<section>`) — flag any bare `/commit/<hash>` link.
5. **One time range, one parent bullet**: several jobs in one range sit under one
   parent (range + one-line summary, no link) as an indented `- [x] [job](link)`
   checklist with no times; never two top-level bullets with the same range. Bulk
   commits collapsed to one job; consecutive same-project intervals merged.
6. Bullet times fall inside an LTM worklog interval for that repo-day (±15 min
   tolerance); unknown starts written `??.?? - HH.MM`, never invented.
7. Only lab-org `[owner/repo]` tags.
8. **No copied day.** Compare each day with all earlier days, with times and dates removed.
   A day whose lines all appear in earlier entries, whose only lab links repeat earlier
   links, or whose only links are another person's commits, comments or PRs, is `REWRITE`: fill it from that day's own commits, or mark the targets
   `- [ ] — pending` if no work exists. The monthly KPI scores a copied day 0
   (`lab-review/scripts/monthly_kpi.py`, `fresh_days`).

Emit the triage as a compact table: `date | status | reasons`. **Only `REWRITE`
and `MISSING` days move to step 3.**

### 3. Rewrite / fill — minimal LLM

- **`REWRITE` days**: recompose the comment body in the current SOP format from
  three inputs — the existing body (preserve achieved targets and any human-written
  notes; drop the `Reviewed by`, AI-marker and `<Upcoming targets>` lines), the LTM intervals (authoritative times), and the
  commit evidence links. Distil old verbose bullets to target-first ≤ 12 words;
  group same-range bullets under one parent; replace `/commit/<hash>` links with the
  `tree/<7hex>#<section>` form (resolve via the tool's `--link-to-files`). Never
  drop information that has no new home — carry it into the linked study-notes or
  flag it in the report.
- **`MISSING` days**: compose fresh entries exactly as `daily-log` Step 2 does
  (hourly summary bullets; LTM-only intervals flagged "no documentation evidence").
- **Edit in place** via the comment id (`gh api --method PATCH .../comments/<id>`);
  create a new comment only for `MISSING` days. Never leave two comments for one day.

### 4. Apply + report

Dry-run first: show the triage table. Then work **in batches of ~10 days** (oldest
first). For each batch, show an old→new body diff for each `REWRITE` day and the full
body for each `MISSING` day, with the comment URL or issue number. Apply a batch only
after an explicit yes on that batch, and report progress per batch so an interruption
loses little. Finish
with `reorder-comments.py --since <epoch> --until today` (dry-run → confirm →
`--apply`) if order changed, and report:
**days audited / OK / rewritten / filled / skipped / still missing evidence**.

## Safety

Read-only until the triage table and diffs are shown and the user confirms. A full
audit touches the whole history — hundreds of comments — so always show the
`REWRITE` count before applying, apply in batches, and require a separate explicit
confirmation for the reorder step. Verify-only run (`--check`) posts nothing.
