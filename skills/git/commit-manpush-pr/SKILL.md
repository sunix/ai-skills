---
name: commit-manpush-pr
description: Commit the current changes with a signed-off (git commit -s) Conventional Commits message, hand the human copy-paste commands to review the diff and push the branch themselves, then, once the push is confirmed or detected, open the pull request or merge request with gh, glab or an available MCP server. Use when the user wants to commit and open a PR/MR but push manually, says "commit, I'll push", or asks for a manual-push PR flow.
---

# Commit, manual push, PR

The agent commits; **the human pushes**; the agent opens the PR (GitHub) or MR (GitLab). The push stays with the human: their credentials, their last look at the diff. Do not run `git push` yourself: that is the point of this skill. If the user explicitly asks you to push after all, that is their call, outside this flow.

## 1. Look before committing

From the repository the change belongs to (`git rev-parse --show-toplevel`), run `git status`, `git diff` and `git diff --staged`. Find the default branch: `git symbolic-ref --short refs/remotes/origin/HEAD` (strip `origin/`), else `main`. Read a few `git log --oneline` lines to match the repository's scopes and tone.

- Stage only what belongs to this change. Leave unrelated untracked files alone and name them in your reply. Never stage secrets (`.env`, keys, credentials).
- If the work mixes unrelated changes, propose one commit per change.

## 2. Branch

If HEAD is the default branch (or detached), create a branch: `git switch -c <type>/<short-kebab-summary>` (e.g. `feat/oci-catalog`, `fix/null-token`). If already on a feature branch, keep it.

## 3. Commit, signed off

Conventional Commits 1.0.0: `<type>(<scope>)!: <subject>`.

- `type`: `feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `style`, `revert`.
- `scope`: optional, the module or package touched; in a release-please monorepo it **must** be the package's component, since it decides what gets bumped.
- `subject`: imperative, lowercase start, no final period, ≤ 72 characters.
- `!` and a `BREAKING CHANGE:` footer for incompatible changes.
- Body: why, not what the diff already shows; wrapped at 72.

Always `git commit -s` (adds `Signed-off-by:` from `user.name`/`user.email`). Pass the message through a file or heredoc (`git commit -s -F -`) so trailers survive. Keep any attribution trailer the environment requires. If a hook rejects the commit, fix the cause and make a **new** commit attempt; never `--no-verify`, never `--amend` a commit that may already be pushed.

Check: `git log -1 --format=%B | grep -q '^Signed-off-by:'`.

## 4. Hand over the push

Print **one** fenced `bash` block the human can paste as is, with absolute paths and the real branch name ([templates/handover.md](templates/handover.md)):

```bash
cd /abs/path/to/repo
git --no-pager log --oneline origin/main..HEAD
git --no-pager diff --stat origin/main...HEAD
git diff origin/main...HEAD; \
  printf 'Push feat/short-summary to origin? [y/N] '; read -r ok; \
  if [ "$ok" = y ]; then git push -u origin feat/short-summary; else echo 'not pushed'; fi
```

The push **asks for confirmation** after the full diff: nothing leaves the machine unless the human types `y`. Keep the diff, the prompt and the push in one logical command (the `\` continuations): bash reads it whole before running it, so the diff pager cannot swallow the pasted lines that follow it, and `read` cannot either. `--no-pager` on the first two lines for the same reason. The `printf`/`read -r`/`if` form works in bash and zsh alike (zsh's `read -p` means something else).

Then say: "Tell me when it is pushed, or I am watching the remote." Use `origin/<default>` that exists locally; if the remote is not fetched, put `git fetch origin` first.

## 5. Wait for the push

Either the human says it is done, or watch: run [templates/wait-for-push.sh](templates/wait-for-push.sh) `<repo> <branch>` in the background (Monitor or a background shell), which polls `git ls-remote` until the remote branch points at local HEAD (default timeout 30 min). Whichever comes first wins; on "done", check once with `git ls-remote origin refs/heads/<branch>` anyway. If the remote SHA differs from HEAD, say so and do not open the PR on a stale branch.

## 6. Open the PR / MR

Detect the forge with [templates/detect-forge.sh](templates/detect-forge.sh) `<repo>`: it prints `github`/`gitlab`/`unknown`, the host, the `owner/repo` path and which of `gh`/`glab` is installed **and** authenticated. Then, in this order:

1. **GitHub + `gh` authenticated**: `gh pr create --base <default> --head <branch> --title "<commit subject>" --body-file <file>`.
2. **GitLab + `glab` authenticated**: `glab mr create --target-branch <default> --source-branch <branch> --title "<commit subject>" --description "$(cat <file>)" --yes`.
3. **An MCP server for that forge is connected** (GitHub: `create_pull_request`; GitLab: `create_merge_request`): use it with the same fields.
4. **None**: give the compare URL (`https://<host>/<path>/compare/<default>...<branch>?expand=1` for GitHub, `https://<host>/<path>/-/merge_requests/new?merge_request[source_branch]=<branch>` for GitLab) and the title and body to paste.

Before creating, check none exists: `gh pr view <branch>` / `glab mr view <branch>`; if one does, give its URL instead. Title = commit subject (for several commits, a subject summarizing them, still Conventional). Body from [templates/pr-body.md](templates/pr-body.md): summary, why, how it was tested, plus any attribution the environment requires. Do not invent test results.

End with the PR/MR URL.

Full prompt: [prompt.md](prompt.md). Human documentation: [README.md](README.md). Worked example: [examples/example-usage.md](examples/example-usage.md).
