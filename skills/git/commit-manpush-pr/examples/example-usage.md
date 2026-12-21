# Example: fix committed by the agent, pushed by the human, PR opened with gh

## The request

> commit this, I'll push, then open the PR

## What the agent does

```bash
$ git status --short
 M src/token.ts
?? notes.txt                     # unrelated: left out and mentioned
$ git switch -c fix/null-token
$ git add src/token.ts
$ git commit -s -F - <<'MSG'
fix(auth): handle a missing token without throwing

An expired session left the token undefined, and the header builder
threw before the login redirect could run.
MSG
$ git log -1 --format=%B | tail -1
Signed-off-by: Jane Doe <jane@example.com>
```

## What it prints

Committed `3f9c2a1` on `fix/null-token`: `fix(auth): handle a missing token without throwing` (signed off).

Review and push from your terminal (the push asks `y` first, after the full diff):

```bash
cd /home/jane/src/webapp
git --no-pager log --oneline origin/main..HEAD
git --no-pager diff --stat origin/main...HEAD
git diff origin/main...HEAD; \
  printf 'Push fix/null-token to origin? [y/N] '; read -r ok; \
  if [ "$ok" = y ]; then git push -u origin fix/null-token; else echo 'not pushed'; fi
```

Tell me when it is pushed, or I am watching `origin/fix/null-token` and will open the PR as soon as it matches `3f9c2a1`.

## Meanwhile, in the background

```bash
$ templates/wait-for-push.sh /home/jane/src/webapp fix/null-token
waiting for origin/fix/null-token to reach 3f9c2a1e04b7 (timeout 1800s)
pushed: origin/fix/null-token = 3f9c2a1e04b7...
```

## Then

```bash
$ templates/detect-forge.sh /home/jane/src/webapp
forge=github
host=github.com
path=jane/webapp
default_branch=main
gh=ready
glab=missing
$ gh pr view fix/null-token        # none yet
$ gh pr create --base main --head fix/null-token \
    --title "fix(auth): handle a missing token without throwing" --body-file /tmp/pr-body.md
https://github.com/jane/webapp/pull/42
```

On a GitLab remote with `glab` logged in, the last step becomes:

```bash
glab mr create --target-branch main --source-branch fix/null-token \
  --title "fix(auth): handle a missing token without throwing" \
  --description "$(cat /tmp/mr-body.md)" --yes
```

## Later: the PR conflicts

A release PR merged on `main` meanwhile bumped a line next to ours in `.release-please-manifest.json`.

```bash
$ templates/pr-state.sh /home/jane/src/webapp fix/null-token github
state=open
url=https://github.com/jane/webapp/pull/42
base=main
conflicts=yes
$ git fetch origin && git rebase origin/main
CONFLICT (content): Merge conflict in .release-please-manifest.json
# keep both: the release's "1.6.0" bump and our new entry
$ git add .release-please-manifest.json && GIT_EDITOR=true git rebase --continue
$ git log --format=%(trailers) origin/main..HEAD | grep Signed-off-by
Signed-off-by: Jane Doe <jane@example.com>
```

Handed over to the human:

```bash
cd /home/jane/src/webapp
git --no-pager log --oneline origin/main..HEAD
git --no-pager diff --stat origin/main...HEAD
git diff origin/main...HEAD; \
  printf 'Force-push (with lease) fix/null-token to origin? [y/N] '; read -r ok; \
  if [ "$ok" = y ]; then git push --force-with-lease origin fix/null-token; else echo 'not pushed'; fi
```

After the push, `pr-state.sh` says `conflicts=no` and `gh pr checks 42` is green.

## On Codefloe (Forgejo)

Same flow; only the forge commands change. `tea` is logged in to codefloe.com once (`tea login add --name codefloe --url https://codefloe.com --token <token>`).

```bash
$ templates/detect-forge.sh /home/jane/src/erasmus
forge=forgejo
host=codefloe.com
path=jane/erasmus
default_branch=main
gh=unauthenticated
glab=missing
tea=ready
$ templates/pr-state.sh /home/jane/src/erasmus fix/null-token forgejo
state=none
$ tea pulls create --remote origin --base main --head fix/null-token \
    --title "fix(auth): handle a missing token without throwing" \
    --description "$(cat /tmp/pr-body.md)"
```
