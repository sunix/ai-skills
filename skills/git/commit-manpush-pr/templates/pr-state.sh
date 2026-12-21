#!/usr/bin/env bash
# Say whether a branch already has a pull request (GitHub with gh, Forgejo/Gitea with tea) or a
# merge request (GitLab with glab), its state and whether it conflicts with its target.
# Read-only, except that for Forgejo it fetches the two branches into origin/* refs.
#
#   pr-state.sh <repo-dir> <branch> <github|gitlab|forgejo>
#
# Prints key=value lines:
#   state=none|open|merged|closed
#   url=<web url>             (when state != none)
#   conflicts=yes|no|unknown  (unknown: the forge has not computed it yet; ask again in a few seconds)
#                             For Forgejo it is computed locally with git: Forgejo's own
#                             `mergeable` flag is false for reasons other than conflicts.
#   base=<target branch>
#
# Exit 0 on success, 1 when the CLI is missing or fails. Without a CLI, use the forge's MCP server
# (GitHub: list pull requests by head; GitLab: list merge requests by source_branch; Forgejo:
# list pull requests and match head) for the same facts.
set -euo pipefail

usage='usage: pr-state.sh <repo-dir> <branch> <github|gitlab|forgejo>'
repo=${1:?$usage}
branch=${2:?$usage}
forge=${3:?$usage}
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
  forgejo)
    # tea finds the login from the remote's host (`tea login add` once per instance).
    out=$(tea pulls list --remote origin --state all --limit 50 \
            --fields index,head,base,state,url,created -o json 2>/dev/null) || {
      echo "tea failed (is there a tea login for this host?)" >&2; exit 1; }
    found=$(BRANCH="$branch" python3 -c '
import json, os, sys
prs = [p for p in json.load(sys.stdin) or [] if p.get("head") == os.environ["BRANCH"]]
prs.sort(key=lambda p: int(p["index"]), reverse=True)  # newest first...
prs.sort(key=lambda p: p.get("state") != "open")       # ...an open one first (stable sort)
if prs:
    p = prs[0]
    for k in ("state", "url", "base"):
        print(f"{k}={p.get(k)}")' <<<"$out")
    if [[ -z "$found" ]]; then echo "state=none"; exit 0; fi
    echo "$found"
    [[ "$found" == state=open* ]] || { echo "conflicts=unknown"; exit 0; }
    base=$(sed -n 's/^base=//p' <<<"$found")
    if ! git fetch -q origin "$base" "$branch" 2>/dev/null; then echo "conflicts=unknown"; exit 0; fi
    ours="origin/$base" theirs="origin/$branch"
    if git merge-tree -h 2>&1 | grep -q -- --write-tree; then   # git >= 2.38
      git merge-tree --write-tree "$ours" "$theirs" >/dev/null 2>&1 && echo "conflicts=no" || echo "conflicts=yes"
    else                                                         # older git: legacy form
      git merge-tree "$(git merge-base "$ours" "$theirs")" "$ours" "$theirs" | grep -q '^+<<<<<<<' \
        && echo "conflicts=yes" || echo "conflicts=no"
    fi
    ;;
  *) echo "unknown forge: $forge" >&2; exit 1 ;;
esac
