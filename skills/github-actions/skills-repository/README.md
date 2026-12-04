# skills-repository

Turn a git repository into a **skills repository**: each agent skill versioned on its own, published as a signed OCI artifact, listed in a [diderot](https://github.com/sunix/diderot) catalog, and installable as a Claude Code plugin. It packages what [sunix/ai-skills](https://github.com/sunix/ai-skills) learned setting this up, traps included.

## Install it with diderot

```bash
diderot add sunix/skills-repository     # from the default catalog
diderot install
```

Or by source:

```bash
diderot add oci://ghcr.io/sunix/skills/skills-repository --version latest
diderot install
```

## What you get

| File | Role |
|------|------|
| `skills/<category>/<name>/SKILL.md` | one directory per skill; the directory name is the artifact name |
| `skills/<category>/<name>/version.txt` | the skill's version, kept by release-please and shipped inside the artifact |
| `release-please-config.json`, `.release-please-manifest.json` | one release-please package per skill: `feat(<name>): …` bumps only that skill |
| `.github/workflows/release-please.yml` | maintains the Release PR; once merged, publishes what it released |
| `.github/workflows/push-skill-to-oci.yml` | pushes skills as `<registry>/<namespace>/<name>:<version>` and `:latest`, signed |
| `scripts/diderot-catalog.py`, `diderot-catalog.yaml` | the catalog `diderot search` and `diderot add <name>` read |
| `.github/workflows/diderot-catalog.yml` | fails a pull request whose catalog is stale |
| `.claude-plugin/plugin.json`, `marketplace.json` | optional: the same repository as a Claude Code plugin marketplace |

## How a release flows

1. A commit `feat(making-of): …` lands on `main`.
2. release-please updates its Release PR: `making-of` 1.4.0 → 1.5.0, its `CHANGELOG.md` and `version.txt`.
3. Merging that PR tags `making-of-v1.5.0` and creates the GitHub Release.
4. The `publish` job of the same workflow runs `push-skill-to-oci.yml` for the released directories only.
5. `diderot push --sign` publishes `ghcr.io/<owner>/skills/making-of:1.5.0` and moves `:latest`, both carrying a sigstore bundle signed by the workflow's identity.

The publish is chained in the release workflow rather than triggered by `release: published`: a Release created with the default `GITHUB_TOKEN` cannot trigger another workflow, and chaining avoids a personal access token.

## Prerequisites and manual steps

These are not in any file, and each one has cost time before:

1. **Settings → Actions → General → Workflow permissions → "Allow GitHub Actions to create and approve pull requests"**. Off by default, per repository. Without it, release-please ends with `GitHub Actions is not permitted to create or approve pull requests.`
2. **First publication.** After merging the setup, run *Publish skills to OCI registry* from the Actions tab with an empty path: it publishes every skill at its seeded `1.0.0`. The button only exists once the workflow is on the default branch.
3. **Package visibility.** Check each new package in the registry. On GHCR, a package may start private; make it public if others should install it without logging in.
4. **Another registry:** add the `REGISTRY_USERNAME` and `REGISTRY_PASSWORD` secrets (below).

## Another registry

Change the two variables at the top of `push-skill-to-oci.yml`, and the `REGISTRY` constant of `scripts/diderot-catalog.py` to match:

```yaml
env:
  REGISTRY: harbor.example.com
  NAMESPACE: platform/skills
```

The login step then uses the `REGISTRY_USERNAME` and `REGISTRY_PASSWORD` secrets, and fails early with a message naming them when they are missing. Use a robot or service account that may push to that namespace. For Amazon ECR, whose password is a short-lived token, replace the login step with `aws-actions/configure-aws-credentials` and `aws-actions/amazon-ecr-login`.

Signing does not depend on the registry: the signature is made with GitHub's OIDC identity and travels inside the artifact.

## Adding a skill later

1. Create `skills/<category>/<name>/SKILL.md`, and a `version.txt` holding `1.0.0`.
2. Add the package to `release-please-config.json`, and `"skills/<category>/<name>": "1.0.0"` to `.release-please-manifest.json`.
3. New category? Add it to `.claude-plugin/plugin.json`'s `skills`.
4. Run `scripts/diderot-catalog.py` and commit `diderot-catalog.yaml`.
5. After merging, dispatch the publish workflow with that skill's path to publish `1.0.0`. From then on, release-please handles it.

## Use the published skills

Register the repository as a catalog once per machine, then add skills by name:

```bash
diderot catalog add acme git+https://github.com/acme/skills
diderot search
diderot add acme/making-of
diderot install
```

`diderot add` declares the signed OCI source and shows its signer before pinning it in `diderot.yaml`:

```text
https://github.com/acme/skills/.github/workflows/push-skill-to-oci.yml@refs/heads/main
```

Behind a firewall that blocks the registry, `diderot add acme/making-of --git` takes the git source instead, which carries no signature.

Without a catalog, `diderot.yaml` can name the source directly:

```yaml
skills:
  - name: making-of
    source: oci://ghcr.io/acme/skills/making-of
    version: "^1.0.0"      # or an exact tag; omitted means latest
targets: [claude]
```

## Things to keep

- **No floating `v1` tag.** It would duplicate what a `^1.0.0` range computes from the tag list, and it reads like a pin while it moves. `latest` cannot be mistaken for one.
- **Do not re-publish an existing version.** Each push writes a fresh `org.opencontainers.image.created`, so the same content gets a different manifest digest ([diderot#21](https://github.com/sunix/diderot/issues/21)). diderot verifies the content digest, which does not change, but the tag is then stable only by convention.
- **Keep the publishing workflow's file name.** The signer identity consumers pin is that file on `refs/heads/main`; renaming it, or publishing from another branch, makes every pinned consumer refuse the next version until they confirm the new signer.
- **Do not hand-edit `version.txt`.** release-please owns it.

## Worked example

[sunix/ai-skills](https://github.com/sunix/ai-skills) runs exactly these templates, with `ghcr.io/sunix/skills`. See [examples/example-usage.md](examples/example-usage.md) for a session.
