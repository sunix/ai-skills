# commit-manpush-pr

Let an agent write the commit and open the pull request, while **you** push. The agent commits with `git commit -s` and a Conventional Commits message, hands you a block to paste that shows the diff and pushes the branch, then opens the PR (GitHub, Forgejo/Gitea such as Codeberg or Codefloe) or MR (GitLab) as soon as the push lands.

Why a manual push: the push is the moment code leaves your machine. Keeping it in your own terminal means your credentials stay out of the agent's shell, and you read the diff one last time before anyone else can.

## Install it with diderot

```bash
diderot add sunix/commit-manpush-pr     # from the default catalog
diderot install
```

Or as part of the Claude Code plugin: `/ai-skills:commit-manpush-pr`.

## The flow

| Step | Who | What |
|------|-----|------|
| 1 | agent | reads `git status` / `git diff`, stages only this change |
| 2 | agent | creates `<type>/<summary>` if you are on the default branch |
| 3 | agent | `git commit -s` with `type(scope): subject` |
| 4 | agent | prints `cd …`, `git log`, `git diff`, then a `[y/N]` prompt guarding `git push -u origin <branch>` |
| 5 | **you** | paste, review, push |
| 6 | agent | notices the push (you say so, or it polls `git ls-remote`) |
| 7 | agent | opens the PR/MR with `gh`, `glab`, `tea`, an MCP server, or gives you the URL |
| 8 | agent | on a conflict: rebases locally, hands you a confirmed `--force-with-lease` push, checks the PR/MR is clean |

### When a PR/MR already exists for the branch

| State | What the agent does |
|-------|---------------------|
| open | adds a commit to the branch (no rewrite), does not open a second PR/MR, gives its URL; proposes a new title/description only if the scope changed |
| merged or closed | does not reuse the branch: creates a new one from the up-to-date default branch and carries the work over |
| none | creates it |

## PR/MR tool selection

`templates/detect-forge.sh` reads the remote URL and checks which CLI is installed and logged in for that host:

| Remote | First choice | Then | Last resort |
|--------|--------------|------|-------------|
| GitHub (github.com or a host containing `github`) | `gh pr create` | GitHub MCP `create_pull_request` | compare URL |
| GitLab (gitlab.com or a host containing `gitlab`) | `glab mr create` | GitLab MCP `create_merge_request` | new-MR URL |
| Forgejo / Gitea (codeberg.org, codefloe.com, a host containing `forgejo`/`gitea`, or any host answering `/api/v1/version`) | `tea pulls create` | Forgejo/Gitea MCP | compare URL |
| Other host | whichever CLI is logged in to it | MCP | URL |

Self-hosted forges: log the CLI in to that host (`gh auth login --hostname ghe.example.com`, `glab auth login --hostname gitlab.example.com`, `tea login add --name codefloe --url https://codefloe.com --token <token>`).

On Forgejo, whether the PR conflicts is computed locally (`git fetch` then `git merge-tree`): its API's `mergeable` flag is also false when nothing conflicts.

## Templates

| File | Role |
|------|------|
| [templates/wait-for-push.sh](templates/wait-for-push.sh) | polls `git ls-remote` until the remote branch equals local HEAD; read-only, 30 min timeout |
| [templates/detect-forge.sh](templates/detect-forge.sh) | prints forge, host, `owner/repo`, default branch, and `gh`/`glab`/`tea` readiness |
| [templates/pr-state.sh](templates/pr-state.sh) | prints whether the branch has a PR/MR (`none`/`open`/`merged`/`closed`), its URL and whether it conflicts, with `gh`, `glab` or `tea` |
| [templates/handover.md](templates/handover.md) | the copy-paste block given to you after the commit |
| [templates/pr-body.md](templates/pr-body.md) | the PR/MR description |

## Notes

- The push is guarded by a `[y/N]` prompt shown after the full diff: pasting the block never pushes by itself.
- `-s` adds a `Signed-off-by:` trailer (DCO). It is not a cryptographic signature; for that, configure `commit.gpgsign` (or SSH signing) in git and it applies on top.
- In a release-please monorepo the commit scope must be the package's component: it decides which package is bumped.
- After a rebase the push is `--force-with-lease`, still behind the `[y/N]` prompt: it refuses if someone else pushed to the branch meanwhile.
- If you push a different commit than the one the agent made, the watcher says so and keeps waiting; no PR is opened on a branch that does not match.
- The agent never uses `--no-verify` nor amends a commit you may already have pushed.
