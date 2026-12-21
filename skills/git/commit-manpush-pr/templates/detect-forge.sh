#!/usr/bin/env bash
# Say where a repository's remote lives and which CLI can open a PR/MR there.
#
#   detect-forge.sh <repo-dir> [remote=origin]
#
# Prints shell-style key=value lines, e.g.:
#   forge=github
#   host=github.com
#   path=sunix/ai-skills
#   default_branch=main
#   gh=ready            # ready | unauthenticated | missing
#   glab=missing
#   tea=missing
#
# forge is github, gitlab or forgejo (Forgejo and Gitea: codefloe.com, codeberg.org...):
# from the host name first (github.com, gitlab.com, codeberg.org, codefloe.com, or a host whose
# name contains github/gitlab/forgejo/gitea), else from the authenticated CLIs, else by asking
# the host's /api/v1/version (Forgejo and Gitea answer it), else "unknown".
# Self-hosted forges need the CLI logged in to that host (gh auth login --hostname ...,
# glab auth login --hostname ..., tea login add --url https://...).
set -euo pipefail

repo=${1:?usage: detect-forge.sh <repo-dir> [remote]}
remote=${2:-origin}
cd "$repo"

url=$(git remote get-url "$remote")
# git@host:owner/repo.git | ssh://git@host[:port]/owner/repo.git | https://host/owner/repo(.git)
case "$url" in
  *://*) rest=${url#*://}; rest=${rest#*@}; host=${rest%%/*}; path=${rest#*/} ;;
  *@*:*) rest=${url#*@}; host=${rest%%:*}; path=${rest#*:} ;;
  *) echo "forge=unknown"; echo "url=$url"; exit 0 ;;
esac
host=${host%%:*}          # drop an ssh port
path=${path%.git}; path=${path%/}

default_branch=$(git symbolic-ref --short "refs/remotes/$remote/HEAD" 2>/dev/null || true)
default_branch=${default_branch#"$remote"/}
default_branch=${default_branch:-main}

cli_state() { # <cli> <host>
  command -v "$1" >/dev/null 2>&1 || { echo missing; return; }
  "$1" auth status --hostname "$2" >/dev/null 2>&1 && echo ready || echo unauthenticated
}
gh_state=$(cli_state gh "$host")
glab_state=$(cli_state glab "$host")
# tea has no `auth status`: it is ready when one of its logins points at this host.
if ! command -v tea >/dev/null 2>&1; then tea_state=missing
elif tea login list -o simple 2>/dev/null | awk '{print $2}' | grep -qE "^https?://$host(:[0-9]+)?/?$"; then tea_state=ready
else tea_state=unauthenticated; fi

case "$host" in
  *github*) forge=github ;;
  *gitlab*) forge=gitlab ;;
  codeberg.org|codefloe.com|*forgejo*|*gitea*) forge=forgejo ;;
  *) if   [[ $gh_state == ready ]];   then forge=github
     elif [[ $glab_state == ready ]]; then forge=gitlab
     elif [[ $tea_state == ready ]];  then forge=forgejo
     elif curl -fsS --max-time 5 "https://$host/api/v1/version" 2>/dev/null | grep -q '"version"'; then forge=forgejo
     else forge=unknown; fi ;;
esac

printf 'forge=%s\nhost=%s\npath=%s\ndefault_branch=%s\ngh=%s\nglab=%s\ntea=%s\n' \
  "$forge" "$host" "$path" "$default_branch" "$gh_state" "$glab_state" "$tea_state"
