#!/usr/bin/env bash
# sync-state.sh — the scope of one /sync-all run, across every device of the member.
#
# WHY THIS EXISTS. The member works in Claude Code and in the VS Code Claude extension,
# on more than one device (the Mac, and the lab DGX through VS Code Remote-SSH). Each
# device keeps its own session transcripts (STM). A sync started on any one of them
# must cover the work on all of them since that device was last synced, and must not
# log the same work twice. So the "last sync" is kept PER DEVICE, on that device, in
# ~/.claude/sync-all.last. A device that was unreachable keeps its old mark, and the
# next sync from anywhere picks its work up from there.
#
# Only device-local sources are read: transcripts under ~/.claude/projects and the
# device's lab clones. Account-level sources (claude.ai chat history, cloud or web
# sessions, account memory) are never read, because a Claude account can be shared
# by several people while a device's home directory is the member's own.
#
# Usage:
#   sync-state.sh scope [--json] [--default-since YYYY-MM-DD] [--remote HOST]... [--no-remote]
#       Per device: reachable, host name, last sync. Then every session that ended
#       after its device's last sync (from stm-window.sh) and every lab repo with
#       pending work (from pending-work.sh). Read-only.
#   sync-state.sh mark --at ISO-8601 DEVICE...
#       Write the sync time on each DEVICE ("local" or an ssh destination). Run it only
#       after the run's writes are done; a device whose work was not logged keeps its
#       old mark.
#
# Devices: this machine, plus PREFS_STM_REMOTES from ~/.claude/identity.sh.
# --default-since: the start for a device that has never been synced (default: 7 days
# ago). /sync-all passes the day after the last day logged on the Daily-log card.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
LTM="${LTM_HOME:-$HOME/Documents/GitHub/llm-skill-ltm}"
PW="$HERE/pending-work.sh"
[ -f "$PW" ] || PW="${DAILY_LOG_HOME:-$HOME/Documents/GitHub/daily-log}/scripts/pending-work.sh"
MARK_REL=".claude/sync-all.last"
export TZ="${STM_TZ:-Asia/Taipei}"

CMD="${1:-scope}"; [ "$#" -gt 0 ] && shift
JSON=0; DEFAULT_SINCE=""; REMOTES=""; NO_REMOTE=0; AT=""; DEVICES=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --json)          JSON=1 ;;
    --default-since) shift; DEFAULT_SINCE="${1:-}" ;;
    --remote)        shift; REMOTES="${REMOTES:+$REMOTES }${1:-}" ;;
    --no-remote)     NO_REMOTE=1 ;;
    --at)            shift; AT="${1:-}" ;;
    -h|--help)       sed -n '2,30p' "$0"; exit 0 ;;
    -*)              echo "sync-state: unknown argument: $1" >&2; exit 2 ;;
    *)               DEVICES="${DEVICES:+$DEVICES }$1" ;;
  esac
  shift
done

SSH() { ssh -o BatchMode=yes -o ConnectTimeout=8 "$@"; }

if [ "$CMD" = "mark" ]; then
  [ -n "$AT" ] || { echo "sync-state: mark needs --at <ISO-8601 time>" >&2; exit 2; }
  python3 -c 'import sys,datetime; datetime.datetime.fromisoformat(sys.argv[1])' "$AT" 2>/dev/null \
    || { echo "sync-state: --at is not an ISO-8601 time: $AT" >&2; exit 2; }
  [ -n "$DEVICES" ] || { echo "sync-state: name the devices to mark (local and/or ssh destinations)" >&2; exit 2; }
  rc=0
  for d in $DEVICES; do
    if [ "$d" = "local" ]; then
      printf '%s\n' "$AT" > "$HOME/$MARK_REL" && echo "marked local ($(hostname -s)) at $AT" || rc=1
    else
      SSH "$d" "printf '%s\n' '$AT' > \"\$HOME/$MARK_REL\"" && echo "marked $d at $AT" \
        || { echo "sync-state: WARNING could not mark $d — its next sync starts from its old mark" >&2; rc=1; }
    fi
  done
  exit "$rc"
fi

[ "$CMD" = "scope" ] || { echo "sync-state: unknown command: $CMD (scope|mark)" >&2; exit 2; }

if [ "$NO_REMOTE" = 0 ] && [ -z "$REMOTES" ]; then
  REMOTES="${STM_REMOTE_HOSTS:-}"
  if [ -z "$REMOTES" ] && [ -f "$HOME/.claude/identity.sh" ]; then
    # shellcheck disable=SC1091
    REMOTES="$( . "$HOME/.claude/identity.sh" >/dev/null 2>&1; printf '%s' "${PREFS_STM_REMOTES:-}" )"
  fi
fi
[ -n "$DEFAULT_SINCE" ] || DEFAULT_SINCE="$(date -d '7 days ago' +%F 2>/dev/null || date -v-7d +%F)"

# --- 1. devices: reachable, host name, last sync -----------------------------------
DEV_FILE="$(mktemp)"; STM_FILE="$(mktemp)"; PEND_FILE="$(mktemp)"
trap 'rm -f "$DEV_FILE" "$STM_FILE" "$PEND_FILE"' EXIT
printf 'local\t%s\t1\t%s\n' "$(hostname -s)" "$(cat "$HOME/$MARK_REL" 2>/dev/null | head -1)" >> "$DEV_FILE"
REACHABLE=""
for d in $REMOTES; do
  if out="$(SSH "$d" "hostname -s; cat \"\$HOME/$MARK_REL\" 2>/dev/null | head -1" 2>/dev/null)"; then
    printf '%s\t%s\t1\t%s\n' "$d" "$(printf '%s\n' "$out" | sed -n 1p)" "$(printf '%s\n' "$out" | sed -n 2p)" >> "$DEV_FILE"
    REACHABLE="${REACHABLE:+$REACHABLE }$d"
  else
    printf '%s\t?\t0\t\n' "$d" >> "$DEV_FILE"
    echo "sync-state: WARNING device '$d' unreachable — its work is NOT in this sync and keeps its old mark" >&2
  fi
done

# --- 2. sessions and pending work, from the reachable devices ----------------------
SINCE="$(python3 - "$DEV_FILE" "$DEFAULT_SINCE" <<'PY'
import sys
from datetime import datetime
dates = []
for line in open(sys.argv[1]):
    dev, host, ok, mark = (line.rstrip("\n").split("\t") + [""] * 4)[:4]
    if ok != "1":
        continue
    try:
        dates.append(datetime.fromisoformat(mark).astimezone().strftime("%Y-%m-%d") if mark else sys.argv[2])
    except ValueError:
        dates.append(sys.argv[2])
print(min(dates) if dates else sys.argv[2])
PY
)"
RFLAGS="--no-remote"
if [ -n "$REACHABLE" ]; then RFLAGS=""; for d in $REACHABLE; do RFLAGS="$RFLAGS --remote $d"; done; fi
# shellcheck disable=SC2086
bash "$LTM/scripts/stm-window.sh" --sessions --json --since "$SINCE" $RFLAGS > "$STM_FILE" 2>/dev/null || echo '[]' > "$STM_FILE"
# shellcheck disable=SC2086
bash "$PW" --json $RFLAGS > "$PEND_FILE" 2>/dev/null || echo '[]' > "$PEND_FILE"

python3 - "$DEV_FILE" "$DEFAULT_SINCE" "$JSON" "$SINCE" "$STM_FILE" "$PEND_FILE" <<'PY'
import json, sys
from datetime import datetime
dev_file, default_since, as_json, since = sys.argv[1], sys.argv[2], sys.argv[3] == "1", sys.argv[4]
def load(p):
    try:
        return json.load(open(p))
    except Exception:
        return []
stm, pend = load(sys.argv[5]), load(sys.argv[6])

devices = []
for line in open(dev_file):
    dev, host, ok, mark = (line.rstrip("\n").split("\t") + [""] * 4)[:4]
    try:
        start = datetime.fromisoformat(mark).astimezone() if mark else None
    except ValueError:
        start = None
    if start is None:
        start = datetime.fromisoformat(default_since + "T00:00:00").astimezone()
    devices.append({"device": dev, "host": host, "reachable": ok == "1",
                    "last_sync": mark or None, "from": start.isoformat(timespec="minutes")})
frm = {d["device"]: datetime.fromisoformat(d["from"]) for d in devices}

def device_of(row):
    src = row.get("sources") or row.get("source") or ""
    return src.split(":")[1] if src.startswith("remote:") else "local"

sessions = []
for r in stm:
    dev = device_of(r)
    if dev not in frm or datetime.fromisoformat(r["end"]) <= frm[dev]:
        continue
    # A session running across the last sync counts only from the mark: the part
    # before it was already logged by that sync.
    start = max(datetime.fromisoformat(r["start"]), frm[dev]).isoformat(timespec="seconds")
    sessions.append({"device": dev, "date": start[:10], "repo": f"{r['owner']}/{r['repo']}",
                     "branch": r.get("branch") or "", "start": start, "end": r["end"],
                     "source": r.get("sources") or r.get("source") or ""})
local_host = devices[0]["host"]
pending = [dict(p, device="local" if p.get("device") == local_host else p.get("device")) for p in pend]

if as_json:
    print(json.dumps({"devices": devices, "sessions": sessions, "pending": pending}, indent=2))
    sys.exit(0)

print("DEVICES")
for d in devices:
    state = "ok" if d["reachable"] else "UNREACHABLE"
    print(f"  {d['device']:<24} {d['host']:<20} {state:<12} last sync: {d['last_sync'] or 'never'}  -> from {d['from']}")
print(f"\nSESSIONS SINCE LAST SYNC ({len(sessions)})")
agg = {}
for s in sessions:
    k = (s["device"], s["date"], s["repo"])
    a = agg.setdefault(k, [s["start"], s["end"], 0])
    a[0], a[1], a[2] = min(a[0], s["start"]), max(a[1], s["end"]), a[2] + 1
for (dev, day, repo), (lo, hi, n) in sorted(agg.items(), key=lambda kv: (kv[0][1], kv[0][0], kv[0][2])):
    print(f"  {day}  {dev:<24} {repo:<45} {lo[11:16]}-{hi[11:16]}  {n} session(s)")
print(f"\nPENDING WORK ({len(pending)})")
for p in pending:
    print(f"  {p['device']:<24} {p['repo']:<45} {p['branch']:<8} dirty={p['dirty']} ahead={p['ahead']}"
          + ("  NO git user.email" if not p.get("git_email") else ""))
PY
