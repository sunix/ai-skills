#!/usr/bin/env bash
# lab.sh: run one section of a hands-on session (a lab, a tutorial, a workshop) in tmux,
# recorded by asciinema, so the agent can read what the human typed and what came back.
#
#   ./lab.sh <NN-slug>              start or resume a section (e.g. 01-installation)
#   ./lab.sh status                 the running section and the recordings
#   ./lab.sh peek [lines]           the live tmux screen and scrollback (what the agent reads)
#   ./lab.sh dump <NN-slug>         the section's cast as plain text, in .making-of/logs/
#   ./lab.sh audit <NN-slug>        paths outside the repository found in the cast
#   ./lab.sh scrub <NN-slug> <text> replace <text> in every event of the cast
#
# asciinema runs INSIDE the tmux pane, not around tmux: closing the editor's terminal or
# detaching (Ctrl-b d) does not stop the recording, and a reboot leaves a valid cast that the
# next run reopens with --append. `exit` in the shell ends the section.
#
# Needs tmux, asciinema (2.x or 3.x) and python3.

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NAME="$(basename "$REPO")"
SESSION="lab"
CASTS="$REPO/.making-of/casts"
LOGS="$REPO/.making-of/logs"
NOTES="$REPO/.making-of/notes"
CURRENT="$REPO/.making-of/.current-section"
IDLE_LIMIT=2   # seconds: longer pauses are shortened on replay

mkdir -p "$CASTS" "$LOGS" "$NOTES"

session_alive() { tmux has-session -t "$SESSION" 2>/dev/null; }

usage() { sed -n '2,15p' "$0"; exit 1; }

cast_of() {
  local cast="$CASTS/${1:?section required}.cast"
  [[ -f "$cast" ]] || { echo "No recording for this section: $cast" >&2; exit 1; }
  echo "$cast"
}

cmd_status() {
  if session_alive; then
    echo "tmux session '$SESSION' running, section: $(cat "$CURRENT" 2>/dev/null || echo '?')"
    tmux list-clients -t "$SESSION" 2>/dev/null | sed 's/^/  client: /' || true
  else
    echo "No tmux session '$SESSION'."
  fi
  echo
  echo "Recordings:"
  ls -lh "$CASTS"/*.cast 2>/dev/null | awk '{print "  " $5 "\t" $9}' || echo "  (none)"
}

cmd_peek() {
  session_alive || { echo "No session '$SESSION': start one with ./lab.sh <NN-slug>." >&2; exit 1; }
  # -S -N: how far back in the scrollback; trailing blank lines of the screen are dropped.
  tmux capture-pane -p -t "$SESSION" -S "-${1:-3000}" | sed -e :a -e '/^\n*$/{$d;N;ba' -e '}'
}

# Prints the text the terminal showed, from a cast's output events. `asciinema cat` would do
# this, but it opens /dev/tty and fails when an agent runs it.
cast_text() {
  python3 - "$1" <<'PY'
import json, re, sys
out = []
with open(sys.argv[1], encoding="utf-8") as f:
    next(f)  # header
    for line in f:
        line = line.strip()
        if not line or line.startswith("#"):  # asciicast v3 allows comment lines
            continue
        _, kind, data = json.loads(line)
        if kind == "o":
            out.append(data)
text = "".join(out)
text = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", text)   # CSI: colours, bracketed paste...
text = re.sub(r"\x1b\][^\x07]*\x07", "", text)       # OSC: window title
text = re.sub(r"\x1b[=>()][A-Za-z0-9]?", "", text)   # other short sequences
sys.stdout.write(text.replace("\r\n", "\n").replace("\r", ""))
PY
}

cmd_dump() {
  local cast; cast="$(cast_of "${1:-}")"
  cast_text "$cast" > "$LOGS/$1.txt"
  echo "$LOGS/$1.txt"
}

# Bash history navigation (arrow keys) echoes commands from other projects into the recording,
# with their paths. Run this before committing a cast, and scrub what does not belong.
cmd_audit() {
  local cast; cast="$(cast_of "${1:-}")"
  local found
  found="$(cast_text "$cast" | grep -noE "(/home/[^/ ]+|/Users/[^/ ]+|/root|/mnt/[a-z])(/[^ '\"]*)?" \
    | grep -vF "$REPO" | sort -u || true)"
  if [[ -z "$found" ]]; then
    echo "No path outside $REPO in $cast."
  else
    echo "Paths outside the repository (line:path), check each before committing:"
    echo "$found" | sed 's/^/  /'
    echo "Remove one with: ./lab.sh scrub $1 '<text>'"
    return 1
  fi
}

cmd_scrub() {
  local cast; cast="$(cast_of "${1:-}")"
  local needle="${2:?text to remove required}"
  # The original is kept outside the repository, so a scrub can be undone but never committed.
  cp "$cast" "${TMPDIR:-/tmp}/$1.cast.$(date +%s).bak"
  python3 - "$cast" "$needle" <<'PY'
import json, sys
path, needle = sys.argv[1], sys.argv[2]
lines = [l for l in open(path, encoding="utf-8").read().split("\n") if l.strip()]
out, n = [lines[0]], 0
for l in lines[1:]:
    if l.startswith("#"):
        out.append(l)
        continue
    t, k, d = json.loads(l)
    if needle in d:
        d = d.replace(needle, "<removed: not part of the session>")
        n += 1
    out.append(json.dumps([t, k, d], ensure_ascii=False))
open(path, "w", encoding="utf-8").write("\n".join(out) + "\n")
print(f"{n} event(s) rewritten in {path}")
PY
}

cmd_start() {
  local section="$1"
  [[ "$section" =~ ^[0-9]{2}-[a-z0-9-]+$ ]] || {
    echo "Section name expected as NN-slug (e.g. 01-installation)." >&2; exit 1; }
  local cast="$CASTS/$section.cast"

  if session_alive; then
    local running; running="$(cat "$CURRENT" 2>/dev/null || echo '?')"
    if [[ "$running" != "$section" ]]; then
      echo "The session '$SESSION' is still recording section '$running'." >&2
      echo "End it with 'exit' in its shell, or resume it: ./lab.sh $running" >&2
      exit 1
    fi
    echo "Resuming session '$SESSION' ($section)..."
    exec tmux attach -t "$SESSION"
  fi

  local append=()
  if [[ -f "$cast" ]]; then
    append=(--append)
    echo "Appending to $cast..."
  else
    echo "Recording $cast..."
  fi
  echo "$section" > "$CURRENT"
  touch "$NOTES/$section.md"

  # The pane runs asciinema, which runs the interactive shell. When the shell exits, asciinema
  # closes the cast, the pane and the session go away: the section is over.
  tmux new-session -d -s "$SESSION" -c "$REPO" \
    "asciinema rec ${append[*]:-} -i $IDLE_LIMIT -t '$NAME — $section' '$cast'; rm -f '$CURRENT'"
  tmux set-option -t "$SESSION" history-limit 50000 >/dev/null
  exec tmux attach -t "$SESSION"
}

case "${1:-}" in
  ""|-h|--help) usage ;;
  status) cmd_status ;;
  peek)   shift; cmd_peek "$@" ;;
  dump)   shift; cmd_dump "$@" ;;
  audit)  shift; cmd_audit "$@" ;;
  scrub)  shift; cmd_scrub "$@" ;;
  *)      cmd_start "$1" ;;
esac
