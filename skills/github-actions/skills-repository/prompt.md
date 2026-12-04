# Prompt: Set up a skills repository

Use this prompt to instruct an AI agent to turn a git repository into a skills repository: skills versioned one by one, published as signed OCI artifacts, listed in a diderot catalog, and installable as a Claude Code plugin.

---

Turn this repository into a skills repository that publishes its agent skills to an OCI registry and can be consumed with diderot (https://github.com/sunix/diderot).

Before writing anything, confirm with me:

- the registry (default `ghcr.io`; for any other, I will add `REGISTRY_USERNAME` and `REGISTRY_PASSWORD` secrets);
- the namespace (default `<owner>/skills`);
- whether the repository should also be a Claude Code plugin marketplace.

Requirements:

- Put each skill in `skills/<category>/<skill-name>/` with a `SKILL.md` whose frontmatter `name` equals the directory name and whose `description` says what the skill does and when to use it.
- Version each skill independently with release-please in manifest mode: `release-please-config.json` with one `simple` package per skill directory (`component` = directory name), `.release-please-manifest.json`, and a `version.txt` in each skill directory, all seeded at `1.0.0`.
- Add `.github/workflows/release-please.yml`: on push to `main`, run `googleapis/release-please-action@v4` with the config and manifest files, then a `publish` job that calls the publishing workflow with `paths_released`, only when `releases_created` is true. The publish job grants `contents: read`, `packages: write` and `id-token: write`.
- Chain the publish inside the release workflow. Do not listen on `release: published`: a Release created with the default `GITHUB_TOKEN` cannot trigger another workflow.
- Add `.github/workflows/push-skill-to-oci.yml`, callable (`workflow_call` with a JSON array of paths) and dispatchable (`workflow_dispatch` with an optional skill path, all skills when empty). It installs diderot with its installer (no build), logs in to the registry (the workflow token for ghcr.io, the two secrets otherwise, failing early with a clear message when they are missing), and for each skill runs `diderot push --sign <dir> <registry>/<namespace>/<name>:<version>` and the same for `:latest`. Lowercase the repository path. Write a summary table of what was published.
- Do not publish a floating major tag such as `v1`.
- Add `scripts/diderot-catalog.py`, which writes `diderot-catalog.yaml` from every `SKILL.md` (name, description, an `oci` source and a `git` source per skill, hand-written external entries kept), and a `diderot-catalog` workflow that runs it with `--check` on pull requests.
- If asked, add `.claude-plugin/plugin.json` listing every category directory in `skills`, and `.claude-plugin/marketplace.json` with one plugin whose source is `./`. Validate with `claude plugin validate .`.
- Comment the YAML to explain each non-obvious decision.

Use the templates in this skill's `templates/` directory as the starting point.

When done, tell me, in your reply:

1. to enable **Settings → Actions → General → Workflow permissions → "Allow GitHub Actions to create and approve pull requests"**, off by default;
2. to dispatch *Publish skills to OCI registry* once after merging, to publish every skill at `1.0.0`;
3. to check the visibility of the new packages in the registry;
4. how a consumer installs a skill: `diderot catalog add <name> git+<this repository>`, `diderot add <skill>`, `diderot install`, and the signer identity `https://github.com/<owner>/<repo>/.github/workflows/push-skill-to-oci.yml@refs/heads/main` that `diderot add` will show.
