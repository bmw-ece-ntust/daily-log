---
name: daily-plan
description: Post the morning daily-plan to the BMW Lab progress issue — the user says in plain words what they want to do today, and this turns it into a checklist of measurable targets (no durations yet; the evening /daily-log fills them in). After posting, gives a LINE "Daily Plan" draft for the lab group. Trigger: /daily-plan, "plan my day", "today I want to ...".
---

## Model — Sonnet 5 for the writing (mandatory)

Same rule as `daily-log`: delegate the composition to the Sonnet-pinned
`project-analyst` sub-agent (or an `Agent` call with `model: "sonnet"`) and keep the
confirm-and-post loop in the main session. Claude cannot switch its own session model,
so delegation is how "run this on Sonnet 5, then carry on as before" is actually done.
See `skills/daily-log/SKILL.md` for the full statement.


# /daily-plan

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
4. **No write is automatic.** A yes on the day's plan is not a yes on the re-plan. The
   `/action-sync` Step 6 re-plan shows its own diff and waits for its own yes.

Writes in this skill: the day's plan comment (new, or an edit of the existing one) and,
on a priority change, the `/action-sync` re-plan.

## Reconcile the skill after every correction

The member's rule: *"Whenever I correct or revise a skill's result, reconcile the
skill."* When the member corrects a plan, fix the plan (new preview, new yes). Then write
the correction into this SKILL.md in the source repo (`daily-log`), reinstall with its
`install.sh`, and show the diff. Commit the skill change only after the member's yes.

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

Cards this skill uses: the Daily-log card. The plan supplement (Step 2) also reads the
execution plan on the Thesis MoM card when it is defined.

Post today's **plan** as the day's comment bubble on the lab progress issue —
**before any work starts** (SOP: *"Do not take any action before planning"*).

**The user just says, in plain words, what they want to do today** (the skill
prompt); this skill turns that into a checklist of measurable targets and posts
it. Everything else — yesterday's leftovers, calendar, `TODO.md` — only
*supplements* what the user said. The evening `/daily-log` step later edits this
same comment in place, converting achieved targets into duration bullets with
evidence links.

Lab orgs only (`bmw-ece-ntust`, `bmw-ntust-internship`, `raycg`).
Target issue: your own daily-log issue (`PREFS_DAILYLOG_ISSUE` in `~/.claude/identity.sh`; Ian's is `bmw-ece-ntust/progress-plan#366`). Auth: `gh` CLI.
Timezone: Asia/Taipei (GMT+8).

## Format

**Copy the SOP template exactly** ([Writing Daily-plan (morning)](https://github.com/bmw-ece-ntust/SOP/blob/master/daily-log.md#writing-daily-plan-morning)).
Where this SKILL.md and the SOP disagree, the SOP wins. The comment holds only
`# yyyy/mm/dd`, `**Short-Term Goal**:`, `**Daily-Log**:` and plain `- [ ] <target>`
lines: no extra sections (no `**Action Items**:`), no sub-bullets, no links (rule of
2026/12/07).

Same skeleton as the daily-log [Formatting Standards](https://github.com/bmw-ece-ntust/SOP/blob/master/daily-log.md#formatting-standards),
so the evening log patches it in place — but targets are a checklist and time
ticks are **optional**:

```markdown
# yyyy/mm/dd

**Short-Term Goal**: <the day's main output, one line>

**Daily-Log**:
- [ ] <target>
- [ ] `hh.mm` : <target>
- [ ] `hh.mm - hh.mm` : <target>
```

Time-tick rules per checklist item:

| Form | When |
| --- | --- |
| `- [ ] <target>` | The default: the member has not stated a time for it |
| `` - [ ] `hh.mm` : <target> `` | The member states a **deadline** |
| `` - [ ] `hh.mm - hh.mm` : <target> `` | A meeting with a **fixed slot** |

- **Targets are measurable deliverables** — an observable output (a figure, a
  passing test, a merged PR, a doc section), never a vague activity
  ("study X", "try Y"). Verb-first, ≤ 12 words.
- **No evidence links at plan time** — links are added in the evening when a
  target is achieved.
- **Short-Term Goal** = the day's main target, one line, ≤ 10 words.
- No `**Reviewed by**:` line and no AI marker: the member's yes on the preview
  is the review.

## Step 1 — Guard: one plan per day

Check whether today's comment already exists on the issue:

```bash
gh issue view <issue> -R <owner>/<repo> --json comments \
  --jq '.comments[] | select(.body | test("^#+ <yyyy/mm/dd>")) | .url'
```

If it exists, **update it in place** (add missing targets) instead of posting a
second comment. Never duplicate a day.

## Step 2 — Build the targets from the user's prompt

**Primary source — the skill prompt.** Read what the user said they want to do
today and turn each intention into one checklist target. Attach a time tick only
when the user gave one: a stated **deadline** → `` `hh.mm` ``; a fixed slot or
meeting → `` `hh.mm - hh.mm` ``; otherwise leave the target plain (`- [ ] …`).
Rephrase each into a measurable deliverable (verb-first, ≤ 12 words); ask the
user to clarify only if an intention is too vague to state as an output.

If the user typed `/daily-plan` with **no description**, don't invent work —
either ask what they plan to do today, or offer the supplements below as a
starting point and let them pick.

**Supplements (only to enrich what the user said, never to override it):**

1. **Yesterday's entry** on the issue: unfinished targets (`- [ ]` with
   `— pending:` / `— blocked:` reasons) — surface these as roll-forward candidates.
2. **Today's calendar events** (meetings) → `` `hh.mm - hh.mm` `` items. Pull via
   `fill-from-calendar.py` in `$DAILY_LOG_HOME` (needs `env.local.yaml`); skip
   silently if not configured. Events tagged `action-sync:` are execution-plan
   blocks, not meetings; the script leaves them out.
3. **`TODO.md` → Now** items of the repo(s) the user mentioned.
4. **The execution plan** (the `Execution Plan` comment in the Thesis Discussion
   issue): today's row of the Weekly plan, plus the next items of the pull-forward
   queue.

**A priority change is a re-plan.** When what the user says today reorders the
plan (for example, "finish the related-work part first today"), post the day's plan
as usual, then run **`/action-sync` Step 6**. It re-sorts the queue, re-fits the days
within capacity, and moves the deadlines. A pending item keeps its missed date struck
through; a future item's date is just replaced. It shows the diff and, on a yes,
moves the Google Calendar events to match.

## Step 3 — Confirm, then post

Show the composed plan as a draft, with the target issue. If the day already has a
comment, show the line diff against its live body and its comment URL instead, and edit
that comment. Only after the user confirms, post a new comment:

```bash
gh issue comment <issue> -R <owner>/<repo> --body-file <draft>
```

**Concise and precise (the member's rule, 10/08; format corrected 2026/12/07).** Each
item is one plain line, `- [ ] <outcome in the paper, ≤ 12 words>`, as in the SOP template.
- **Outcome.** Name the section and what it will say or show. Leave out the reasoning.
- **No links and no minutes reference at plan time.** The evening log adds the evidence.
- **No invented time ticks.** Only a meeting with a fixed slot gets `hh.mm - hh.mm`. Only
  a deadline the member states gets `hh.mm`.
- **Example.** Too long:
  `Sec. I-A3 Dynamic RA-RU Allocation and Transient Analysis finished: why reservation
  makes R_i vary, and why only a transient model captures it`. Right:
  `- [ ] Sec. I-A3 dynamic RA-RU allocation finished`.
- **LINE summary lines** (Step 4) may name the meeting a target comes from, in brackets
  and with no link: `Sec. 1.1: finish the dynamic RA-RU part (10/06 Prof. Gu)`.

## Step 4 — LINE draft for the lab group (always)

After the plan is posted, give the member the LINE message for it, without being asked:

```
yyyy/mm/dd: Daily Plan

<html_url of the day's comment on the Daily-log card>

Summary:
1. <the day's first target, as paper text>
2. <next target>
```

- **Summary.** One line per main target, 1 to 4 lines, in priority order. Name the
  minutes that asked for a target when that is why it comes first ("from the 10/06
  meeting with Prof. Gu").
- **Today's step, not yesterday's list.** A carried-over target stays `- [ ]`, but name
  today's next step of it. Never paste the previous day's plan unchanged: the evening log
  must add a new result line at that day's commit hash (SOP `daily-log.md`, "Each day
  records its own progress").
- **Today's targets, not yesterday's meeting summary.** The 10/07 Daily Plan repeated
  the 10/06 meeting summary word for word, so the group could not see what the day was
  for.

**The rules every LINE draft follows**, taken from the member's own messages in the lab
group (10/02 to 10/07):
- **Header.** The first line is `yyyy/mm/dd: <Kind>`, where the kind is `Daily Plan`,
  `Daily Progress` or `Meeting with Prof. <Name>`.
- **Link.** Then a blank line and the GitHub comment the message is about: the day's
  comment on the Daily-log card for a plan or progress, the minutes comment on the Thesis
  MoM card for a meeting.
- **Summary.** Then `Summary:` and 1 to 4 numbered lines.
- **Results.** Only a Daily Progress adds `Results:` with the Overleaf link.
- **Paper text, not activity.** Each line names paper text: the section, paragraph or
  table, in the member's own numbering (`Sec. 1.1 Related Work`, `Sec. 1.2
  Contributions`). Prof. Ray told the group on 10/02: *"Read paper is NOT your goal.
  Stick your goal on the paper."* So "Read X" is never a summary line. What reading
  produced, such as a row of the comparison table or a sentence of Section I, is.
- **Draft only.** Give one fenced block, ready to paste, and never send it. The member
  posts it. A mention such as `@Pengwenlong Gu` cannot be made from the text; tell the
  member to tag the professor in LINE.

## Hand-off to the evening log

The `/daily-log` posting step (and the `git push` auto flow) must find this
comment and **edit it in place**: each achieved target becomes a
`` `hh:mm - hh:mm` `` duration bullet with its evidence link; unachieved targets
stay `- [ ]` with a ` — pending: <reason>` suffix and roll into the next
morning's plan.

## Safety

Never post without showing the draft and getting confirmation. Never create a
second comment for a day that already has one.

## Reference

- SOP: https://github.com/bmw-ece-ntust/SOP/blob/master/daily-log.md#writing-daily-plan-morning
- Issue: the member's own, `PREFS_DAILYLOG_ISSUE` (Ian's: bmw-ece-ntust/progress-plan#366)
