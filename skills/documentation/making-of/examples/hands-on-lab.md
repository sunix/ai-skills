# Example: hands-on mode on a Kubernetes lab

The author follows Stéphane Robert's [Kubernetes observability lab](https://blog.stephane-robert.info/docs/observabilite/labs/) with the agent beside them. The session was in French; outputs are translated, otherwise as recorded. The lab expects Minikube; the author already has kind. Module 00 sets up the cluster, Helm, three Helm repositories and two namespaces.

## Setting up

The agent copies `templates/lab.sh` to the repository root, adds `.making-of/logs/*.txt` to `.gitignore`, and writes `00-setup/validate.sh` from `templates/validate.sh`, one check per criterion of the module:

```text
1. one node Ready             (kubectl get nodes)
2. two namespaces Active      (kubectl get ns observability otel-demo)
3. three Helm repos, with the exact names later modules install from
```

The author starts the section:

```bash
./lab.sh 00-setup
```

## The loop, one step

> **Agent:** Next, the Prometheus charts. Type:
> `helm repo add prometheus-community https://prometheus-community.github.io/helm-charts`
> You should see `"prometheus-community" has been added to your repositories`.

The author types it. The agent runs `./lab.sh peek` and reads:

```text
$ helm repo add promotheus-community https://prometheus-community.github.io/helm-charts
"promotheus-community" has been added to your repositories
```

> **Agent:** One letter is off: you added `promotheus-community`. Module 02 runs `helm install … prometheus-community/kube-prometheus-stack`, which will not find it. The URL is right, only the local name is wrong, so type:
> `helm repo remove promotheus-community && helm repo add prometheus-community https://prometheus-community.github.io/helm-charts`

This is the step the loop exists for. In the session this example comes from, the author followed a README alone and the agent only read the recording at the end. The lab's own check, `helm repo list | grep -E "prometheus|grafana|open-telemetry"`, was retyped by hand with the same typo, and it passed. The typo survived the whole module.

## The proof

Before the fix, inside the recording, the author runs the section's script:

```text
=== 3. Three Helm repos, with the exact names later modules use ===
❌ helm repo prometheus-community missing, but its URL is declared as "promotheus-community"
   → helm repo remove promotheus-community && helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
✅ helm repo grafana-community
✅ helm repo open-telemetry
❌ 1 check(s) failed, 9 passed.
```

They paste the suggested command, then run the same script again on the same cluster:

```text
✅ helm repo prometheus-community
✅ helm repo grafana-community
✅ helm repo open-telemetry
✅ Section validated (10 checks).
```

Only the alias changed between the two runs, which is why the green one means something.

## Before committing

The author types `exit`, which ends the section. The agent dumps the cast and audits it:

```text
$ ./lab.sh dump 00-setup
.making-of/logs/00-setup.txt
$ ./lab.sh audit 00-setup
Paths outside the repository (line:path), check each before committing:
  212:/home/<user>/<another project>
Remove one with: ./lab.sh scrub 00-setup '<text>'
```

Arrow-key navigation in the bash history had replayed a command from another project. The agent scrubs that command, audits again until it is clean, and the entry says the cast was scrubbed of an unrelated command, without quoting it.

## The entry

Written at the end from `.making-of/notes/00-setup.md`, the dump and the conversation:

- **Goal:** the module's three acceptance criteria, quoted from the lab.
- **Deviations:** a table: kind instead of Minikube (the host has 7 GB of RAM, below the lab's 8), and no `minikube stop` equivalent in kind, with links to kind's documentation.
- **What happened:** the steps as typed, quoted from the dump, with the typo, the catch, and the fix.
- **Proof:** `validate.sh` trimmed to the Helm check, then the red run and the green run above.
