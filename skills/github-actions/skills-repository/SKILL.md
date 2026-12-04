---
name: skills-repository
description: Turn a git repository into a skills repository whose agent skills are versioned one by one with release-please, published as signed OCI artifacts (ghcr.io by default), listed in a diderot catalog and usable as a Claude Code plugin marketplace. Use when the user wants to publish their own skills, set up a skills repo, release skills with GitHub Actions, or make skills installable with diderot.
---

# Set up a skills repository

Make the current repository publish its agent skills the way [sunix/ai-skills](https://github.com/sunix/ai-skills) does: each skill released on its own, pushed to an OCI registry under its semver tag and `latest`, signed by the publishing workflow, and installable with [diderot](https://github.com/sunix/diderot). Every template is in [templates/](templates/); copy them, do not fetch them from elsewhere.

Ask the user first, unless the repository already answers:

- **Registry**: `ghcr.io` (default, nothing to configure) or another one (Harbor, Artifactory, Nexus...). Another registry needs the `REGISTRY_USERNAME` and `REGISTRY_PASSWORD` secrets.
- **Namespace**: default `<owner>/skills`, so a skill lands at `ghcr.io/<owner>/skills/<name>`.
- **Plugin marketplace**: whether the repository should also install as a Claude Code plugin (recommended, costs two JSON files).

## Steps

1. **Layout.** One directory per skill: `skills/<category>/<skill-name>/SKILL.md`, kebab-case, `name` in the frontmatter equal to the directory name. Move existing skills there if they live elsewhere; the directory name becomes the artifact name.
2. **Per-skill versions.** Copy [templates/release-please-config.json](templates/release-please-config.json) to the root and [templates/release-please-manifest.json](templates/release-please-manifest.json) to `.release-please-manifest.json`. One package per skill directory, `release-type: simple`, `component` = the directory name. Seed each skill at `1.0.0`: in the manifest and in a `version.txt` inside the skill directory. Commit scopes then decide what moves: `feat(<skill>): …` bumps only that skill.
3. **Workflows.** Copy [templates/workflows/release-please.yml](templates/workflows/release-please.yml) and [templates/workflows/push-skill-to-oci.yml](templates/workflows/push-skill-to-oci.yml) to `.github/workflows/`. Set `REGISTRY` and `NAMESPACE` at the top of the second one. Keep the file name `push-skill-to-oci.yml`: it is the signer identity consumers pin.
4. **Catalog.** Copy [templates/scripts/diderot-catalog.py](templates/scripts/diderot-catalog.py) to `scripts/`, set `REGISTRY` and `REPO` at its top, run it to write `diderot-catalog.yaml`, and copy [templates/workflows/diderot-catalog.yml](templates/workflows/diderot-catalog.yml) so CI fails when the catalog is stale.
5. **Plugin marketplace** (if wanted). Copy [templates/claude-plugin/](templates/claude-plugin/) to `.claude-plugin/`, list every category directory in `plugin.json`'s `skills` (Claude Code scans each one level deep), and check with `claude plugin validate .`.
6. **Tell the user the four things they must do by hand** (see below), in your reply, not only in a file.
7. **First publication.** Once merged, dispatch *Publish skills to OCI registry* with an empty path to publish every skill at `1.0.0`. After that, merging release-please's Release PR publishes what it released.
8. **Consuming side.** End by showing how to install a skill from it (see [README.md](README.md#use-the-published-skills)): `diderot catalog add`, `diderot add <name>`, `diderot install`, and the signer to expect.

## The traps — say these to the user explicitly

- **"Allow GitHub Actions to create and approve pull requests"** (Settings → Actions → General → Workflow permissions) is off by default, per repository. Without it release-please fails on its last step and no Release PR appears.
- **`id-token: write` must be granted by the caller.** `release-please.yml`'s publish job grants it; removing it makes GitHub refuse the whole run at startup (`startup_failure`), release-please included, so nothing is tagged.
- **A `workflow_dispatch` workflow cannot be dispatched until it is on the default branch.** Test the publish after merging; renaming the file later breaks the signer identity consumers pinned.
- **Check the package visibility.** A new GHCR package may start private; make it public (package settings) if others should install without logging in.

Also keep: no floating `v1` tag (a `^1.0.0` range does that job, and `latest` cannot be mistaken for a pin), and do not re-publish an existing version: each push writes a new manifest timestamp, so the same content gets a different manifest digest.

Full prompt: [prompt.md](prompt.md). Human documentation, other registries and consumption: [README.md](README.md). Worked example: [examples/example-usage.md](examples/example-usage.md).
