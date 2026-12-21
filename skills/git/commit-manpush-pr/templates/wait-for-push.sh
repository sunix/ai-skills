#!/usr/bin/env bash
# Wait until a branch is pushed: polls the remote until refs/heads/<branch> points at the
# local HEAD. Prints the SHA and exits 0 when it does, exits 1 on timeout, 2 on bad usage.
#
#   wait-for-push.sh <repo-dir> <branch> [remote=origin] [timeout-seconds=1800] [interval=10]
#
# Runs read-only (git ls-remote): it never pushes, fetches into refs or changes the work tree.
# A remote SHA that exists but differs from HEAD is reported once (the human pushed something
# else, or an older commit) and polling continues: they may push again.
set -euo pipefail

repo=${1:?usage: wait-for-push.sh <repo-dir> <branch> [remote] [timeout] [interval]}
branch=${2:?usage: wait-for-push.sh <repo-dir> <branch> [remote] [timeout] [interval]}
remote=${3:-origin}
timeout=${4:-1800}
interval=${5:-10}

cd "$repo" || exit 2
head=$(git rev-parse HEAD)
deadline=$(( $(date +%s) + timeout ))
warned=""

echo "waiting for $remote/$branch to reach ${head:0:12} (timeout ${timeout}s)"
while :; do
  # GIT_TERMINAL_PROMPT=0: never block on a credential prompt in the background.
  remote_sha=$(GIT_TERMINAL_PROMPT=0 git ls-remote "$remote" "refs/heads/$branch" 2>/dev/null | cut -f1 || true)
  if [[ "$remote_sha" == "$head" ]]; then
    echo "pushed: $remote/$branch = $head"
    exit 0
  fi
  if [[ -n "$remote_sha" && "$remote_sha" != "$warned" ]]; then
    echo "note: $remote/$branch is at ${remote_sha:0:12}, not local HEAD ${head:0:12}; still waiting"
    warned=$remote_sha
  fi
  if (( $(date +%s) >= deadline )); then
    echo "timeout: $remote/$branch never reached ${head:0:12}" >&2
    exit 1
  fi
  sleep "$interval"
done
