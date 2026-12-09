#!/usr/bin/env bash
# pending-work.sh — list lab repos with uncommitted or unpushed work, on this machine
# and on every remote device, for the /daily-log Step 0 sweep.
#
# WHY THIS EXISTS. Work done through VS Code Remote-SSH (for example on the lab DGX)
# lives in that device's clones, not in the Mac's. A sweep of the Mac's
# ~/Documents/GitHub alone therefore never commits it, its commits never reach GitHub,
# and the daily-log has no evidence for it. This script runs the same scan on each
# device over SSH. It needs nothing installed on the remote: the script sends itself
# through `ssh host bash -s`.
#
# Read-only: it runs git status / git log / git config only, and never commits.
#
# Usage:
#   pending-work.sh [--remote HOST]... [--no-remote] [--json] [--all]
#
#   --remote HOST  a device to scan, repeatable (ssh destination with key login).
#                  Default: PREFS_STM_REMOTES from ~/.claude/identity.sh.
#   --no-remote    scan this machine only
#   --json         JSON array instead of TSV
#   --all          list clean lab repos too
#
# Columns: device, path, owner/repo, branch, dirty (changed files), ahead (unpushed
# commits; "no-upstream" when the branch has none), git_email (empty = commits on
# that device will fail until user.email is set there).
set -uo pipefail
SELF="$0"
LTM="${LTM_HOME:-$HOME/Documents/GitHub/llm-skill-ltm}"

REMOTES=""; NO_REMOTE=0; JSON=0; ALL=0; INNER=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --remote)    shift; REMOTES="${REMOTES:+$REMOTES }${1:-}" ;;
    --no-remote) NO_REMOTE=1 ;;
    --json)      JSON=1 ;;
    --all)       ALL=1 ;;
    --inner)     INNER=1 ;;   # internal: the scan itself, rows only
    -h|--help)   sed -n '2,25p' "$SELF"; exit 0 ;;
    *) echo "pending-work: unknown argument: $1" >&2; exit 2 ;;
  esac
  shift
done

if [ "$INNER" = 1 ]; then
  dev="$(hostname -s 2>/dev/null || echo unknown)"
  email="$(git config --global user.email 2>/dev/null || true)"
  for g in "$HOME"/Documents/GitHub/*/.git; do
    [ -d "$g" ] || continue
    r="${g%/.git}"
    url="$(git -C "$r" remote get-url origin 2>/dev/null)" || continue
    slug="$(printf '%s' "$url" | sed -E 's#(git@[^:]+:|https?://[^/]+/)##; s#\.git$##')"
    owner="${slug%%/*}"
    case " $LAB_ORGS " in *" $owner "*) ;; *)
      case " ${LAB_REPOS:-} " in *" $slug "*) ;; *) continue ;; esac ;;
    esac
    branch="$(git -C "$r" rev-parse --abbrev-ref HEAD 2>/dev/null || echo '?')"
    dirty="$(git -C "$r" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
    if git -C "$r" rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
      ahead="$(git -C "$r" rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)"
    else
      ahead="no-upstream"
    fi
    e="$(git -C "$r" config user.email 2>/dev/null || printf '%s' "$email")"
    if [ "$ALL" = 1 ] || [ "$dirty" != 0 ] || [ "$ahead" != 0 ]; then
      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$dev" "$r" "$slug" "$branch" "$dirty" "$ahead" "$e"
    fi
  done
  exit 0
fi

# Lab eligibility comes from this machine's lab.config and is passed to every device,
# so all devices are filtered by the same rule.
set -a
# shellcheck disable=SC1091
[ -f "$LTM/lab.config" ] && . "$LTM/lab.config"
set +a
LAB_ORGS="${LAB_ORGS:-bmw-ece-ntust bmw-ntust-internship raycg}"

if [ "$NO_REMOTE" = 0 ] && [ -z "$REMOTES" ]; then
  REMOTES="${STM_REMOTE_HOSTS:-}"
  if [ -z "$REMOTES" ] && [ -f "$HOME/.claude/identity.sh" ]; then
    # shellcheck disable=SC1091
    REMOTES="$( . "$HOME/.claude/identity.sh" >/dev/null 2>&1; printf '%s' "${PREFS_STM_REMOTES:-}" )"
  fi
fi

FLAGS="--inner"; [ "$ALL" = 1 ] && FLAGS="$FLAGS --all"
ROWS="$(LAB_ORGS="$LAB_ORGS" LAB_REPOS="${LAB_REPOS:-}" bash "$SELF" $FLAGS)"
if [ "$NO_REMOTE" = 0 ]; then
  for host in $REMOTES; do
    out="$(ssh -o BatchMode=yes -o ConnectTimeout=8 "$host" \
             "LAB_ORGS='$LAB_ORGS' LAB_REPOS='${LAB_REPOS:-}' bash -s -- $FLAGS" < "$SELF" 2>/dev/null)" \
      || { echo "pending-work: WARNING remote device '$host' unreachable — its repos were NOT scanned" >&2; continue; }
    # Label rows with the ssh destination, which is what the sweep must ssh back to.
    [ -n "$out" ] && ROWS="${ROWS:+$ROWS
}$(printf '%s\n' "$out" | awk -F'\t' -v h="$host" 'BEGIN{OFS="\t"} {$1=h; print}')"
  done
fi

if [ "$JSON" = 1 ]; then
  printf '%s\n' "$ROWS" | python3 -c '
import json, sys
keys = ["device", "path", "repo", "branch", "dirty", "ahead", "git_email"]
print(json.dumps([dict(zip(keys, l.rstrip("\n").split("\t"))) for l in sys.stdin if l.strip()], indent=2))'
else
  printf 'device\tpath\trepo\tbranch\tdirty\tahead\tgit_email\n'
  [ -n "$ROWS" ] && printf '%s\n' "$ROWS"
fi
exit 0
