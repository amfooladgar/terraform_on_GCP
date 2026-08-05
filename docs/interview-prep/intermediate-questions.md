# Interview Prep: Intermediate Questions (Mid-Level)

15 questions on remote state mechanics, IAM management, and design decisions embedded in
this repo's use case.

---

**Q1: How does a GCS backend achieve state locking without a separate lock service?**

A: GCS provides strongly-consistent writes, which is enough to implement locking without
a dedicated coordination service (unlike, say, some backends that need a separate
DynamoDB-style lock table). When Terraform starts an operation, it writes a lock object;
GCS's consistency guarantees ensure a second concurrent Terraform run sees that lock
reliably and waits or fails, rather than racing to write conflicting state.

---

**Q2: Why can't the `backend "gcs"` block's `bucket` argument reference `var.state_bucket`?**

A: Backend blocks cannot reference variables, locals, or resource attributes at all —
every value must be a literal. This is because backend initialization happens before
Terraform has evaluated any variables or providers; Terraform needs to know where to find
state before it can even begin processing the rest of the config, since the state itself
might be what defines those values. See the comment on the `terraform { backend "gcs" {
} }` block in
[`use-cases/gke-artifact-registry/main.tf`](../../use-cases/gke-artifact-registry/main.tf).

---

**Q3: Explain the `remove_default_node_pool` pattern used in this repo's GKE cluster.**

A: GKE normally provisions a "default" node pool automatically alongside the cluster.
This use case sets `remove_default_node_pool = true` and defines its own
`google_container_node_pool` resource instead, because the default pool can't be fully
customized in place — separating the cluster and node-pool resources gives full control
over machine type, autoscaling bounds, and OAuth scopes, and lets you add, replace, or
migrate node pools independently of the cluster's own lifecycle (e.g. for a zero-downtime
migration to a new machine type).

---

**Q4: What's the cost/availability tradeoff of `preemptible = true` on the node pool?**

A: Preemptible (and the newer Spot) VMs cost roughly 60-91% less than standard VMs, in
exchange for GCP being able to reclaim them with only 30 seconds' notice and a hard
24-hour maximum lifetime. It's a good fit for stateless, horizontally-scaled,
fault-tolerant workloads — which describes most things running on Kubernetes — but a poor
fit for anything that can't tolerate sudden node loss without built-in redundancy, like a
single-replica stateful service without proper pod disruption budgets.

---

**Q5: The node pool's `oauth_scopes` only include `logging.write` and `monitoring`. Why not
just grant `cloud-platform` and simplify things?**

A: `oauth_scopes` controls what GCP APIs the node's *default service account* can call
from inside the VM — broad scopes like `cloud-platform` are an anti-pattern for node
service accounts because they grant every pod running on that node implicit API access,
regardless of what that specific workload actually needs. The recommended approach for
workloads that need GCP API access (e.g. pushing to Artifact Registry) is Workload
Identity: binding a narrowly-scoped, dedicated IAM service account to the specific
Kubernetes service account that workload runs as, rather than widening node-wide scopes.

---

**Q6: What's the difference between `count` and `for_each`, and when would you choose one
over the other?**

A: `count` creates N near-identical copies indexed numerically (`0..N-1`); `for_each`
creates one instance per entry in a map or set, keyed by a stable identifier. The
practical difference shows up on removal: deleting an item from the middle of a
`count`-driven list shifts every subsequent numeric index, which Terraform sees as
destroy-and-recreate for everything after the removed item. `for_each` only affects the
specific entry removed. Prefer `for_each` whenever the items aren't truly interchangeable
— e.g. a set of named Artifact Registry repositories, each with distinct config.

---

**Q7: Explain the three ways Terraform can manage GCP IAM on a resource, and why you
shouldn't mix them for the same role.**

A: `_iam_binding` is authoritative for one role — it overwrites the member list for that
role to exactly match what's declared, removing anyone added outside Terraform.
`_iam_member` is additive for one role + one member, safe to combine with bindings managed
elsewhere since it only ever touches its own single member. `_iam_policy` is authoritative
for the *entire* IAM policy on the resource, every role at once — the most powerful and
most dangerous, since applying it removes any role/member not explicitly listed. Mixing
`_iam_binding` and `_iam_member` for the *same role* causes perpetual drift, since
whichever applies last fights the other for control of that role's member list. This use
case picks `_iam_binding` for `roles/artifactregistry.writer` — see
[`docs/tutorial/05-artifact-registry.md`](../tutorial/05-artifact-registry.md).

---

**Q8: What is a Terraform workspace, and would this repo's use case benefit from one?**

A: A workspace gives a single config multiple, independent state files (e.g. one per
dev/staging/prod) without duplicating code. This use case doesn't use workspaces — it
targets one environment by design, driven by `terraform.tfvars`. Workspaces would help if
you wanted, say, `dev` and `prod` copies of this exact cluster config with different
`machine_type`/`max_node_count` values, but many teams prefer separate directories or
separate state files with explicit `-backend-config` over workspaces for environments
that need genuinely different review/approval processes, since workspaces share the same
`.tf` code and are easy to apply against the wrong one by accident.

---

**Q9: When would you use `terraform state mv` instead of just letting a resource be
destroyed and recreated?**

A: When you rename a resource in code, or move it into/out of a module, and want to
preserve the real infrastructure instead of destroying and recreating it. `state mv`
updates the state file's resource address to match the new name/location without
touching real infrastructure. A `terraform plan` immediately after should show *no
changes* if the move fully matches the resource's new declaration — any diff means the
address doesn't fully correspond yet.

---

**Q10: What is configuration drift, and how do you detect and reconcile it in this
repo's workflow?**

A: Drift is when real infrastructure no longer matches what Terraform's state believes is
true — usually because someone changed something by hand (e.g. via the Cloud Console)
outside Terraform. `terraform plan` detects it automatically by refreshing against real
state before diffing; `terraform plan -refresh-only` shows exactly what drifted without
proposing to apply anything. From there you either `apply -refresh-only` to accept the
drift into state, or run a normal `apply` to push your config back over it.

---

**Q11: Why does the state bucket in this use case enable `versioning`, and what
specifically does it protect against?**

A: `versioning { enabled = true }` keeps every previous version of the state file instead
of overwriting in place. It protects against a bad or corrupted state write — without it,
a botched `apply` or a manual `state push` mistake can permanently lose track of your real
infrastructure, since the state file itself would be silently overwritten with no way
back. With versioning on, you can retrieve a prior good version from GCS object history.

---

**Q12: What's the difference between `deletion_protection` and `force_destroy`, and
where does each appear in this use case?**

A: `deletion_protection` (on `google_container_cluster.primary`, set `false` here) is a
Terraform/GKE-API-level guard against destroying the *cluster itself*. `force_destroy`
(on `google_storage_bucket.state`, set `true` here) is a GCS-level flag allowing a bucket
to be destroyed even while it still contains objects (state versions), which would
otherwise block deletion. Both trade safety for convenience in this learning repo — a
production version of either resource would typically flip these, especially
`force_destroy`, to avoid accidentally destroying state history.

---

**Q13: Explain the "chicken-and-egg" problem with this repo's remote state bucket.**

A: The `backend "gcs"` block points at a bucket that `google_storage_bucket.state` — a
resource in this *same config* — is supposed to create. On a brand-new project, that
bucket doesn't exist yet, but the backend needs it to exist before `terraform init` can
even connect. The fix is a one-time bootstrap: create the bucket first (either via a
single local-state-only apply, or manually with `gcloud storage buckets create`), *then*
enable the backend block and let Terraform migrate to remote state. After that, the
config is self-referential in a good way — it manages the very bucket that stores its own
state.

---

**Q14: What's the practical difference between a regional and a zonal GKE cluster, and
which does this use case create?**

A: A regional cluster (created by passing a *region* to `location`, as this use case
does) replicates the control plane across multiple zones within that region for high
availability — an outage in one zone doesn't take the API server down. A zonal cluster
(passing a *zone* instead) has a single-zone control plane: cheaper and simpler, but a
zone outage takes the control plane with it. This use case's `location = var.region`
makes it regional.

---

**Q15: If a teammate manually grants a second service account `roles/artifactregistry.writer`
in the Cloud Console after this config has been applied, what happens on the next
`terraform apply`?**

A: Because this use case manages that role with `_iam_binding` (authoritative for that
one role), the next `plan`/`apply` will show a diff removing the manually-added member —
`_iam_binding` overwrites the member list to exactly match what's declared in Terraform,
regardless of what's been added outside it. If that manual addition should persist, it
needs to be added to the `members` list in `main.tf` instead (or the config should switch
that role to `_iam_member`, which is additive rather than authoritative).
