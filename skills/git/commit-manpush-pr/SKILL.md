---
name: commit-manpush-pr
description: Commit the current changes with a signed-off (git commit -s) Conventional Commits message, hand the human copy-paste commands to review the diff and push the branch themselves, then, once the push is confirmed or detected, open the pull request or merge request on GitHub (gh), GitLab (glab) or Forgejo/Gitea such as Codeberg or Codefloe (tea), or through an available MCP server, reusing an open one and resolving conflicts with a confirmed force-with-lease push. Use when the user wants to commit and open a PR/MR but push manually, says "commit, I'll push", or asks for a manual-push PR flow.
---

# Commit, manual push, PR

The agent commits; **the human pushes**; the agent opens the PR (GitHub, Forgejo/Gitea) or MR (GitLab). The push stays with the human: their credentials, their last look at the diff. Do not run `git push` yourself: that is the point of this skill. If the user explicitly asks you to push after all, that is their call, outside this flow.

## 1. Look before committing

From the repository the change belongs to (`git rev-parse --show-toplevel`), run `git status`, `git diff` and `git diff --staged`. Find the default branch: `git symbolic-ref --short refs/remotes/origin/HEAD` (strip `origin/`), else `main`. Read a few `git log --oneline` lines to match the repository's scopes and tone.

- Stage only what belongs to this change. Leave unrelated untracked files alone and name them in your reply. Never stage secrets (`.env`, keys, credentials).
- If the work mixes unrelated changes, propose one commit per change.

## 2. Branch

If HEAD is the default branch (or detached), create a branch: `git switch -c <type>/<short-kebab-summary>` (e.g. `feat/oci-catalog`, `fix/null-token`).

On a feature branch, first ask the forge what already exists for it: [templates/pr-state.sh](templates/pr-state.sh) `<repo> <branch> <github|gitlab|forgejo>` (forge from step 6's `detect-forge.sh`) prints `state=none|open|merged|closed`, the URL and `conflicts=yes|no|unknown`.

- **`none`**: keep the branch; the PR/MR is created in step 6.
- **`open`**: keep the branch and **add** a commit to it (never amend or rewrite what the reviewers have seen). Step 6 then updates rather than creates. If it says `conflicts=yes`, do step 7 after the push.
- **`merged` or `closed`**: do not commit on it: pushing there would not reach the merged PR, and a closed one was closed on purpose. `git fetch origin`, then `git switch -c <new-branch> origin/<default>` and bring the uncommitted work along (it follows the switch when it does not clash; otherwise `git stash` first, `git stash pop` after). Say so to the human.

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

Detect the forge with [templates/detect-forge.sh](templates/detect-forge.sh) `<repo>`: it prints `github`/`gitlab`/`forgejo`/`unknown` (`forgejo` covers Forgejo and Gitea: codeberg.org, codefloe.com, self-hosted), the host, the `owner/repo` path and which of `gh`/`glab`/`tea` is installed **and** logged in to that host. Then, in this order:

1. **GitHub + `gh` authenticated**: `gh pr create --base <default> --head <branch> --title "<commit subject>" --body-file <file>`.
2. **GitLab + `glab` authenticated**: `glab mr create --target-branch <default> --source-branch <branch> --title "<commit subject>" --description "$(cat <file>)" --yes`.
3. **Forgejo/Gitea + `tea` logged in to the host**: `tea pulls create --remote origin --base <default> --head <branch> --title "<commit subject>" --description "$(cat <file>)"`. `--remote origin` makes tea pick the login matching the remote's host.
4. **An MCP server for that forge is connected** (GitHub: `create_pull_request`; GitLab: `create_merge_request`; Forgejo/Gitea: the forgejo or gitea MCP server's pull request creation tool): use it with the same fields.
5. **None**: give the compare URL (`https://<host>/<path>/compare/<default>...<branch>?expand=1` for GitHub, `https://<host>/<path>/compare/<default>...<branch>` for Forgejo/Gitea, `https://<host>/<path>/-/merge_requests/new?merge_request[source_branch]=<branch>` for GitLab) and the title and body to paste.

**Check first** with `pr-state.sh` (step 2), right before creating, since the human may have opened one meanwhile:

- **`open`**: do not create a second one. Give its URL, and say what the new commits add. If they change the scope, propose an updated title or description and apply it only once the human agrees (`gh pr edit <n> --title … --body-file …`, `glab mr update <iid> --title … --description …`, `tea pulls edit <n> --remote origin --title … --description …`, or the MCP equivalent). If `conflicts=yes`, go to step 7.
- **`merged`/`closed`** on the branch just pushed: should not happen after step 2; if it does, say so and create a new PR/MR only if the human asks.
- **`none`**: create, as below.

Title = commit subject (for several commits, a subject summarizing them, still Conventional). Body from [templates/pr-body.md](templates/pr-body.md): summary, why, how it was tested, plus any attribution the environment requires. Do not invent test results.

End with the PR/MR URL.

## 7. Conflicts with the target branch

When `pr-state.sh` says `conflicts=yes` (right after opening, or when the human reports one), resolve it locally; the human pushes again.

1. `git fetch origin`, then `git rebase origin/<default>` (or `git merge origin/<default>` if the repository's history shows it merges rather than rebases, or the human prefers it: a merge needs no force-push).
2. Resolve each conflict by **intent**, not by picking a side: lists and version manifests usually keep both sides (e.g. the target's release bump plus your new entry); generated files (catalogs, lock files, indexes) are regenerated with their generator rather than hand-merged; when both sides changed the same logic differently, show the human both and ask.
3. Re-run what checks the change: validators, tests, generators in `--check` mode. Verify every commit still carries its `Signed-off-by:` (`git log --format=%(trailers) origin/<default>..HEAD`).
4. Hand over again (step 4) with, after a rebase, `git push --force-with-lease origin <branch>` in the confirmed command and the prompt saying **force-push**; after a merge, the plain push. Never `--force` without lease: the lease refuses if someone else pushed to the branch, and then you fetch and redo the rebase on top of their work.
5. Wait (step 5: `wait-for-push.sh` compares with the new HEAD, so it works after a rewrite), then run `pr-state.sh` again until `conflicts` is `no` (it may say `unknown` for a few seconds while the forge recomputes), and report the URL and the CI state (`gh pr checks <n>` / `glab ci status` / `tea pulls list --remote origin --fields index,ci`). On Forgejo, `pr-state.sh` computes `conflicts` locally with `git merge-tree`, because Forgejo's `mergeable` flag is false for other reasons too.

Full prompt: [prompt.md](prompt.md). Human documentation: [README.md](README.md). Worked example: [examples/example-usage.md](examples/example-usage.md).
