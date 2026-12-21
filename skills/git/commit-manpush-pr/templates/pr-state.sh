#!/usr/bin/env bash
# Say whether a branch already has a pull request (GitHub, gh) or merge request (GitLab, glab),
# its state and whether it conflicts with its target. Read-only.
#
#   pr-state.sh <repo-dir> <branch> <github|gitlab>
#
# Prints key=value lines:
#   state=none|open|merged|closed
#   url=<web url>             (when state != none)
#   conflicts=yes|no|unknown  (unknown: the forge has not computed it yet; ask again in a few seconds)
#   base=<target branch>
#
# Exit 0 on success, 1 when the CLI is missing or fails. Without a CLI, use the forge's MCP server
# (GitHub: list pull requests by head; GitLab: list merge requests by source_branch) for the same facts.
set -euo pipefail

repo=${1:?usage: pr-state.sh <repo-dir> <branch> <github|gitlab>}
branch=${2:?usage: pr-state.sh <repo-dir> <branch> <github|gitlab>}
forge=${3:?usage: pr-state.sh <repo-dir> <branch> <github|gitlab>}
cd "$repo"

case "$forge" in
  github)
    # Most recent PR whose head is this branch, any state: an open one wins over older closed ones.
    gh pr list --head "$branch" --state all --limit 20 \
      --json state,url,mergeable,baseRefName,createdAt --jq '
        (map(select(.state == "OPEN")) + (sort_by(.createdAt) | reverse)) | first
        | if . == null then "state=none" else
            "state=\(.state | ascii_downcase)\nurl=\(.url)\nbase=\(.baseRefName)\nconflicts=\(
              {"CONFLICTING": "yes", "MERGEABLE": "no"}[.mergeable] // "unknown")"
          end'
    ;;
  gitlab)
    out=$(glab mr list --source-branch "$branch" --all --output json 2>/dev/null) || {
      echo "glab failed" >&2; exit 1; }
    # `glab mr list` does not always fill has_conflicts; ask `glab mr view` for the chosen one.
    iid=$(python3 -c '
import json, sys
mrs = json.load(sys.stdin) or []
mrs.sort(key=lambda m: m.get("created_at", ""), reverse=True)  # newest first...
mrs.sort(key=lambda m: m.get("state") != "opened")              # ...an open one first (stable sort)
print(mrs[0]["iid"] if mrs else "")' <<<"$out")
    if [[ -z "$iid" ]]; then echo "state=none"; exit 0; fi
    glab mr view "$iid" --output json | python3 -c '
import json, sys
m = json.load(sys.stdin)
state = {"opened": "open", "merged": "merged", "closed": "closed", "locked": "closed"}.get(m.get("state"), m.get("state"))
c = m.get("has_conflicts")
status = m.get("detailed_merge_status", "")
conflicts = "yes" if c or status == "conflict" else ("unknown" if status in ("checking", "unchecked", "preparing") else "no")
for k, v in (("state", state), ("url", m.get("web_url")), ("base", m.get("target_branch")), ("conflicts", conflicts)):
    print(f"{k}={v}")'
    ;;
  *) echo "unknown forge: $forge" >&2; exit 1 ;;
esac
