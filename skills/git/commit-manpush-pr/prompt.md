# Prompt: Commit, manual push, PR

Use this prompt to have an AI agent commit your changes, let you push them yourself, and then open the pull request or merge request.

---

Commit my current changes and prepare a pull request, but **do not push**: I push myself.

1. From the repository root, look at `git status`, `git diff`, `git diff --staged` and recent `git log --oneline` to understand the change and the repository's commit style. Stage only the files that belong to this change; list any you leave out. Never stage secrets.
2. If I am on the default branch, create a branch named `<type>/<short-kebab-summary>`.
3. Commit with `git commit -s` and a Conventional Commits 1.0.0 message: `<type>(<scope>): <subject>`, imperative subject under 72 characters, a body explaining why, `!` and `BREAKING CHANGE:` for incompatible changes. If the repository uses release-please per package, the scope must be the package's component. Do not use `--no-verify`. Verify the `Signed-off-by:` trailer is present.
4. Give me one copy-pasteable bash block: `cd` to the absolute repository path, `git --no-pager log --oneline origin/<default>..HEAD`, `git --no-pager diff --stat origin/<default>...HEAD`, then, as one command continued with `\` so the pager cannot swallow pasted lines, `git diff origin/<default>...HEAD`, a `[y/N]` prompt (`printf` + `read -r`, portable to zsh), and `git push -u origin <branch>` only if I answer `y`.
5. Wait for the push: either I tell you, or you poll `git ls-remote origin refs/heads/<branch>` in the background until it equals local HEAD. Do not open anything on a branch whose remote SHA differs from HEAD.
6. Open the pull request (GitHub, Forgejo/Gitea such as Codeberg or Codefloe) or merge request (GitLab) against the default branch, using the first available of: `gh pr create`, `glab mr create`, `tea pulls create --remote origin`, a connected GitHub/GitLab/Forgejo MCP server, or else give me the compare URL with the title and body to paste. Check first that one does not already exist. Title: the commit subject. Body: summary, why, changes, how it was tested (only what was actually run).
7. Reply with the PR/MR URL.

If a PR/MR already exists for the branch: when it is open, add a commit (never rewrite it), do not open a second one, give its URL and propose a new title or description only if the scope changed; when it is merged or closed, do not reuse the branch, start a new one from the up-to-date default branch.

If the PR/MR conflicts with its target: fetch, rebase onto `origin/<default>` (or merge, if that is the repository's habit), resolve by intent (keep both sides of lists and manifests, regenerate generated files, ask me when both sides changed the same logic), re-run the checks, keep the `Signed-off-by:` trailers, then hand me the same confirmed block with `git push --force-with-lease`, never plain `--force`. Watch for the push and confirm the PR/MR no longer conflicts.

Use the scripts in this skill's `templates/` directory: `detect-forge.sh` to find the forge and the usable CLI, `pr-state.sh` to find an existing PR/MR and its conflicts, `wait-for-push.sh` to watch the remote.
