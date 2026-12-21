<!-- The block the agent prints after committing. Replace every <placeholder>; keep absolute paths
     so it works from any terminal. Add `git fetch origin` first when origin/<default> is unknown. -->

Committed `<short-sha>` on `<branch>`: `<commit subject>` (signed off).

Review and push from your terminal (the push asks `y` first, after the full diff):

```bash
cd <absolute repo path>
git --no-pager log --oneline origin/<default>..HEAD
git --no-pager diff --stat origin/<default>...HEAD
git diff origin/<default>...HEAD; \
  printf 'Push <branch> to origin? [y/N] '; read -r ok; \
  if [ "$ok" = y ]; then git push -u origin <branch>; else echo 'not pushed'; fi
```

<!-- After a rebase (step 7), the last two lines become:
  printf 'Force-push (with lease) <branch> to origin? [y/N] '; read -r ok; \
  if [ "$ok" = y ]; then git push --force-with-lease origin <branch>; else echo 'not pushed'; fi
-->

Tell me when it is pushed, or I am watching `origin/<branch>` and will open the <PR|MR> as soon as it matches `<short-sha>`.
