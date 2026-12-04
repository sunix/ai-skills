# Example: publishing a team's skills from `acme/skills`

## Starting point

```text
acme/skills
├── README.md
├── code-review/SKILL.md
└── incident-report/SKILL.md
```

Two skills at the root, no workflow, nothing published.

## The request

> Set up this repository so our skills are released and installable with diderot. We use ghcr.io, and we want it as a Claude Code plugin too.

## What the agent does

1. Moves the skills under a category, keeping their names:

   ```text
   skills/engineering/code-review/SKILL.md
   skills/engineering/incident-report/SKILL.md
   ```

2. Seeds versions: `version.txt` holding `1.0.0` in each directory, and

   ```json
   {
     "skills/engineering/code-review": "1.0.0",
     "skills/engineering/incident-report": "1.0.0"
   }
   ```

   in `.release-please-manifest.json`, with the two matching packages in `release-please-config.json`.

3. Copies `release-please.yml` and `push-skill-to-oci.yml` into `.github/workflows/`, leaving `REGISTRY: ghcr.io` and `NAMESPACE: ${{ github.repository_owner }}/skills`.

4. Copies `scripts/diderot-catalog.py`, sets

   ```python
   REGISTRY = "ghcr.io/acme/skills"
   REPO = "https://github.com/acme/skills"
   ```

   runs it, and commits the generated `diderot-catalog.yaml`:

   ```yaml
   skills:
   - name: code-review
     description: Review a pull request against the team's checklist...
     oci: oci://ghcr.io/acme/skills/code-review
     git: git+https://github.com/acme/skills#skills/engineering/code-review
   - name: incident-report
     ...
   ```

5. Adds `.claude-plugin/plugin.json` with `"skills": ["./skills/engineering"]` and the marketplace file, then runs `claude plugin validate .`.

6. Ends its reply with the manual steps:

   > Before merging: enable **Settings → Actions → General → "Allow GitHub Actions to create and approve pull requests"**, or release-please cannot open its Release PR.
   > After merging: run **Actions → Publish skills to OCI registry** with an empty path, to publish both skills at 1.0.0, then check that the two packages under ghcr.io/acme are public.
   > To install one: `diderot catalog add acme git+https://github.com/acme/skills`, then `diderot add acme/code-review` and `diderot install`. diderot shows the signer `https://github.com/acme/skills/.github/workflows/push-skill-to-oci.yml@refs/heads/main` and asks before pinning it.

## Afterwards

A commit `feat(code-review): add the security checklist` makes release-please propose `code-review` 1.1.0, and only that skill. Merging the Release PR publishes `ghcr.io/acme/skills/code-review:1.1.0` and moves `:latest`; a consumer on `version: "^1.0.0"` gets it at the next `diderot update`, and `diderot status` shows it as `OUTDATED` until `diderot install`.
