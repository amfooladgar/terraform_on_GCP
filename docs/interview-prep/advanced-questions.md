# Interview Prep: Advanced Questions (Senior / Staff-Level)

15 questions on architecture, security, and operating Terraform at scale — the kind of
depth expected once you're past "how do I write a resource block" and into "how do I run
this safely across a whole org."

---

**Q1: How would you structure Terraform for multiple environments (dev/staging/prod),
and what are the tradeoffs versus workspaces?**

A: Two dominant patterns: (a) **separate state per environment via directory structure**
— e.g. `environments/dev/`, `environments/prod/`, each with its own backend config and
`.tfvars`, sharing common resource definitions via modules — or (b) **Terraform
workspaces**, one config with multiple named state files. Directories give stronger
isolation: different IAM permissions per directory, no risk of running `apply` against
prod while believing you're in the `dev` workspace, and independent module version
pinning per environment. Workspaces are lighter-weight and reduce code duplication but
share the same `.tf` files and the same blast radius for a config mistake — a bug in the
shared code affects every environment simultaneously the moment someone forgets which
workspace is selected. For anything where a prod mistake is costly, directories (or
fully separate repos/state) are the safer default; this repo's single use case doesn't
need either since it targets one environment by design.

---

**Q2: How do you keep secrets out of Terraform state, given that state files often
contain resource attributes in plaintext?**

A: There's no way to fully keep *all* sensitive data out of state — if a resource
attribute is sensitive (e.g. a generated database password), it will exist in state
regardless of `sensitive = true` (which only suppresses it from CLI/log output, not from
the state file itself). The real mitigations: (1) restrict state bucket IAM tightly —
only the identities that actually need it, since state access is equivalent to secret
access; (2) enable encryption at rest (GCS buckets are encrypted by default, and you can
layer a customer-managed encryption key for stricter control); (3) prefer secret managers
(GCP Secret Manager) for values Terraform doesn't need to *generate*, referencing them via
data sources instead of storing them as resource arguments; (4) enable state bucket
versioning + object-level audit logging so any state access is traceable.

---

**Q3: Explain Workload Identity Federation in depth, and why it's preferred over
service-account key files for CI/CD.**

A: WIF lets an external identity provider (GitHub Actions' OIDC token issuer, GitLab CI,
another cloud's IAM) exchange a short-lived, cryptographically-verifiable token for GCP
credentials by impersonating a GCP service account — configured once via a Workload
Identity Pool and Provider that trusts that external issuer for specific, scoped
conditions (e.g. "only from this exact GitHub repo and branch"). No key file is ever
generated, downloaded, or stored anywhere. Compare to a service-account key file (as this
repo's `account.json` demonstrates for learning purposes): a key never expires on its own
— if it leaks via a misconfigured log, a committed file, or an exfiltrated CI cache, it's
valid until someone notices and manually revokes it. WIF tokens are short-lived and scoped
to the specific CI run that requested them, so a compromised CI log or cache exposes
nothing reusable.

---

**Q4: In a large org with many teams running Terraform against the same GCP project, how
do you avoid IAM bindings from different configs conflicting with each other?**

A: The core rule from
[`docs/tutorial/05-artifact-registry.md`](../tutorial/05-artifact-registry.md) applies at
scale, too: never let two different configs (or a config and manual changes) both use
`_iam_binding`/`_iam_policy` for the *same role on the same resource* — they'll fight over
authoritative control and cause perpetual plan drift. At org scale, the practical pattern
is to assign clear ownership per resource/role combination (usually enforced by directory
or repo boundaries, sometimes by a policy-as-code gate like OPA/Conftest checking PRs),
and default to `_iam_member` for any role that legitimately needs contributions from
multiple independent configs, since it's additive and conflict-safe by construction.

---

**Q5: Walk through what happens, mechanically, if two CI jobs run `terraform apply`
against this repo's use case at the same moment.**

A: Both jobs run `init` and connect to the same GCS backend. Whichever acquires the state
lock first (a lock object write, made safe by GCS's strongly-consistent writes) proceeds;
the second either blocks waiting for the lock (default behavior) or fails immediately with
a lock-acquisition error, depending on Terraform's retry configuration. The blocked job,
once the first completes and releases the lock, re-reads the now-updated state and
computes its plan against *that*, not the stale state it originally read — so it won't
blindly apply a plan computed against outdated state. If the first job crashes without
releasing the lock, the second (and everyone else) stays blocked until someone
investigates and, after confirming no run is actually still active, runs
`terraform force-unlock`.

---

**Q6: How would you migrate this use case's node pool to a new machine type with zero
workload downtime, given `machine_type` forces resource replacement?**

A: Because the cluster and node pool are already separate resources (thanks to
`remove_default_node_pool = true`), you add a **second** `google_container_node_pool`
resource block with the new `machine_type`, `terraform apply` to create it alongside the
existing pool (both attached to the same cluster), then drain/cordon the old pool's nodes
so the scheduler moves pods to the new pool (`kubectl drain` per node, or GKE's built-in
node pool migration tooling), and only once workloads have fully shifted, remove the old
node pool's resource block and `apply` again to tear it down. At no point does the
cluster's control plane go down, and pod-level availability depends only on your
workloads having enough replicas/PodDisruptionBudgets to tolerate the rolling drain.

---

**Q7: How does Terraform decide the order to create resources, and when does it
parallelize?**

A: Terraform builds a dependency graph from every explicit `depends_on` and every
implicit reference (like this use case's node pool referencing
`google_container_cluster.primary.name`, which forces the cluster to be created first).
Resources with no dependency relationship to each other — e.g. this use case's state
bucket and the Artifact Registry repository, which don't reference each other at all —
can be created in parallel, up to Terraform's configurable parallelism limit
(`-parallelism=N`, default 10). This is also exactly why implicit references matter for
correctness, not just convenience: omitting a reference that should exist (or using
`depends_on` to paper over a design that should use a real reference) risks Terraform
parallelizing two resources that actually need to be sequenced.

---

**Q8: What's the specific organizational risk of using
`google_artifact_registry_repository_iam_policy` instead of `_iam_binding` in a repo
like this one, once it's part of a larger org's Terraform footprint?**

A: `_iam_policy` is authoritative for *every* role on the resource simultaneously, not
just the one you're trying to manage. If another team, or a different automation, has
separately granted `roles/artifactregistry.reader` to some other service account (for a
completely unrelated reason), applying an `_iam_policy` block from this config that only
lists the writer role would silently strip that reader grant the next time this config
runs — with no warning, because from this config's perspective it's just enforcing "the
policy should be exactly what I declared." `_iam_binding`, scoped to one role, can't cause
that kind of collateral damage outside the role it's explicitly managing.

---

**Q9: How would you refactor this repo's `templates/` directory so the 6 starter
templates share common patterns without duplicating code?**

A: Extract genuinely shared, stable interfaces into reusable modules (e.g. a
`modules/gcp-service-account` module used by both `gcp-iam-service-account` and anywhere
else a dedicated SA is needed), while keeping each template's `main.tf` as a thin,
readable composition of modules plus resource-specific config — the goal of a *template*
is to be immediately understandable end-to-end, so over-abstracting into deeply nested
modules can actually hurt the "immediately usable, learn by reading" goal this repo is
built around. The practical line: extract a module only when the same non-trivial block
is duplicated 3+ times with no meaningful variation; otherwise, prefer a little
repetition that keeps each template self-contained and readable in isolation.

---

**Q10: `sensitive = true` on a Terraform output hides it from CLI/log output — where does
that value still exist in plaintext, and why isn't `sensitive` a complete solution?**

A: It still exists in plaintext in the state file (both the local copy, if any, and the
remote GCS object), since state has to hold the resource's real attributes for Terraform
to function. `sensitive` only prevents *incidental* exposure — it stops the value from
appearing in `terraform plan`/`apply` console output or, if your CI redacts based on
Terraform's own sensitivity marking, in CI logs. It does not encrypt or restrict the
state file itself. Real protection for genuinely sensitive values means restricting IAM
on the state bucket (see Q2) and, where possible, avoiding having Terraform generate or
store the secret at all — e.g. referencing a value already in Secret Manager via a data
source instead of outputting it.

---

**Q11: Design a CI/CD pipeline for this repo's use case. What runs on a pull request
versus on merge?**

A: On PR: `terraform fmt -check`, `terraform validate`, and `terraform plan` (against the
real backend, using read-level or plan-level credentials, ideally via Workload Identity
Federation rather than a stored key) with the plan output posted as a PR comment for
human review — never `apply` on a PR, since PR branches are untrusted until reviewed. On
merge to the main branch: re-run `plan` for a final check, then `apply` with
`-auto-approve` using a more privileged CI identity, ideally gated by a required approval
step for anything touching production-tagged resources. Separately, a scheduled
(cron) `plan -refresh-only` or `plan -detailed-exitcode` run against `main` catches drift
introduced outside the pipeline (manual console changes) between deploys.

---

**Q12: At what scale do preemptible/spot nodes stop being a clear win, and how do you
design workloads to tolerate their interruption model?**

A: The cost savings (60-91%) are compelling at almost any scale for genuinely
stateless, horizontally-scaled workloads — the risk isn't scale, it's *workload shape*.
Interruption tolerance requires: multiple replicas spread across nodes (so losing one
node's worth of pods doesn't cause an outage), PodDisruptionBudgets to prevent GKE's own
maintenance from evicting too many replicas at once, readiness/liveness probes so
traffic doesn't route to a pod mid-shutdown, and ideally the 30-second preemption notice
wired into a `preStop` hook for graceful shutdown. At very large scale, a common
refinement is a *mixed* node pool strategy — a small `min_node_count` of standard
(non-preemptible) nodes as an always-available floor (this use case's own
`min_node_count = 1` gestures at this idea, though it doesn't mix preemptible/standard
within one pool), with the bulk of capacity on preemptible/spot for elastic scale-out.

---

**Q13: Why does a team commit `.terraform.lock.hcl` but not `.terraform/`, and what
breaks if you get this backwards?**

A: `.terraform.lock.hcl` is small, text-based, and records *which* provider versions were
selected — exactly the kind of thing you want reproducible across every machine and CI
run, the same reasoning as any language's dependency lockfile. `.terraform/` is the
actual downloaded provider binaries and cached modules — large, platform-specific
(a macOS ARM binary won't run in a Linux CI container), and fully regenerable from
`terraform init` plus the lock file. Committing `.terraform/` bloats the repo with binaries
that won't even work cross-platform; failing to commit the lock file means different
runs can silently resolve different provider versions, defeating the reproducibility the
lock file exists to guarantee.

---

**Q14: How would you achieve a zero-downtime node pool replacement in this use case
given `deletion_protection` currently guards the *cluster*, not the node pool?**

A: `deletion_protection` on `google_container_cluster.primary` only blocks destroying the
cluster resource itself — it has no bearing on node pool replacement, which is governed
instead by which `node_config` fields are "ForceNew" at the API level (e.g.
`machine_type`). The zero-downtime pattern (detailed in Q6) — add a new pool, drain the
old one, remove the old pool's resource block — works regardless of the cluster's
`deletion_protection` setting, precisely because it never touches the cluster resource at
all, only node pool resources attached to it.

---

**Q15: What's the tradeoff between one large Terraform state file for an entire
project versus splitting state per service/team, and how would you evaluate it for a
growing org?**

A: A single state file means every `plan`/`apply` refreshes and locks against *everything*
that config manages — slower runs as the config grows, and a lock held by one team's
change blocks every other team's `apply` in the meantime. It also means a mistake (bad
`-target`, accidental `destroy`) has the largest possible blast radius. Splitting state
per service/team (each with its own backend, own state bucket or prefix) shrinks blast
radius and unblocks independent teams from each other, at the cost of needing explicit
cross-references between configs (via `terraform_remote_state` data sources or a shared
values mechanism) for anything genuinely shared, like a VPC network multiple services
attach to. The evaluation heuristic: split along the same boundaries you'd want separate
IAM permissions and separate on-call ownership for — if two pieces of infrastructure are
owned and changed by different teams, they almost always belong in different state.
