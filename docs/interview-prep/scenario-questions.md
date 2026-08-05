# Interview Prep: Scenario Questions

10 "what would you actually do" questions, grounded in this repo's use case. These are
the kind of questions that test whether you understand consequences, not just syntax.

---

**Scenario 1: A teammate manually deletes the Artifact Registry repository from the
Cloud Console. What does the next `terraform plan` show, and what do you do?**

A: `plan` refreshes state against real infrastructure first, discovers the repository no
longer exists, and shows it as `+` (to be created) — Terraform doesn't distinguish "never
existed" from "existed and was deleted outside my control," it just sees state says it
should exist and reality says it doesn't. Reviewing the plan, you'd confirm this is
expected drift (not something you want to investigate further, like whether the deletion
was intentional), then `apply` to recreate it. If the deletion was actually intentional
and you don't want it recreated, the right move is removing the resource block from
`main.tf` first, so the plan reflects "stop managing this" rather than "recreate what was
deleted."

---

**Scenario 2: You need to grant a second CI service account push access to the Artifact
Registry repository without disrupting the existing service account's access. How?**

A: Since this repo uses `_iam_binding` (authoritative for the whole member list of that
role), the fix is simply adding the new service account to the existing `members` list in
`main.tf`:

```hcl
members = [
  "serviceAccount:terraform-sa@your-gcp-project-id.iam.gserviceaccount.com",
  "serviceAccount:new-ci-sa@your-gcp-project-id.iam.gserviceaccount.com",
]
```

then `apply`. The wrong move would be manually adding the second SA in the Cloud Console
— since `_iam_binding` is authoritative, the next `apply` from this config would silently
remove it again (see [`docs/tutorial/05-artifact-registry.md`](../tutorial/05-artifact-registry.md)).

---

**Scenario 3: A CI job applying this config crashed mid-run, and now every subsequent
`plan`/`apply` fails with a state lock error. Walk through recovery.**

A: First, confirm nothing is actually still running — check the CI system for any job
still in progress against this config, since force-unlocking while a real apply is active
can corrupt state. Once confirmed clear, `terraform plan` will report the lock ID in its
error message; run `terraform force-unlock LOCK_ID`. After unlocking, run a fresh
`terraform plan` before trusting anything — the crashed run may have partially applied
changes, so the plan output tells you whether state and reality are still in sync or
whether some resources were left half-created.

---

**Scenario 4: Production's cluster has `deletion_protection = true`, and you need to
change the node pool's `machine_type` — a ForceNew field that would normally trigger a
destroy-and-recreate. How do you do this without downtime and without touching the
cluster's deletion protection?**

A: `deletion_protection` only guards the *cluster* resource, not the node pool — so it's
not actually in the way here. The zero-downtime path: add a second
`google_container_node_pool` block with the new `machine_type`, `apply` (creates the new
pool alongside the old one, cluster untouched), drain the old pool's nodes so workloads
reschedule onto the new pool, then remove the old node pool's resource block and `apply`
again to tear it down. At no point does this require touching, disabling, or overriding
`deletion_protection` on the cluster.

---

**Scenario 5: You've inherited a Terraform repo that's only ever used local state
(`terraform.tfstate` in the working directory, on one person's laptop). You need to move
the whole team onto shared GCS remote state without losing track of existing
infrastructure. Walk through it.**

A: (1) Create the GCS state bucket first — either by hand with `gcloud storage buckets
create`, or by temporarily commenting out the eventual `backend` block and letting a
`google_storage_bucket` resource create it under local state, same as this repo's own
bootstrap. (2) Add the `backend "gcs" { bucket = "...", prefix = "..." }` block to the
config. (3) Run `terraform init` — Terraform detects the backend change and offers to
migrate existing local state into it; confirm yes. (4) Verify with `terraform plan` that
it shows *no changes* (confirming the migrated state still matches reality). (5) Add
`*.tfstate*` to `.gitignore` if it wasn't already, and make sure the old local state file
is deleted from the laptop/repo so nobody accidentally reverts to it. (6) Grant the team
(and CI) IAM access to the new state bucket.

---

**Scenario 6: On a fresh clone of this repo, `terraform plan` wants to destroy and
recreate the entire GKE cluster, even though nobody changed `main.tf`. Diagnose.**

A: Most likely causes, in order of likelihood: (a) the fresh clone is pointed at a
*different* backend/state than the one that actually created the existing cluster — e.g.
missing or wrong `terraform.tfvars`, so `var.state_bucket`-derived values don't match, and
Terraform genuinely has no state for this cluster, hence "create" rather than "recreate";
(b) a provider version mismatch between what created the cluster and what this clone
resolved, where a changed default behavior in the new provider version reads as a diff on
a field that wasn't explicitly set in config; (c) actual drift on a ForceNew field changed
outside Terraform. First step: `terraform state list` — if the cluster isn't listed at
all, it's (a), a state/backend mismatch, not a real destructive plan against the tracked
resource.

---

**Scenario 7: `terraform apply` fails with `Error 409: resource already exists` when
creating the state bucket in a brand-new project, in CI. What's going on and how do you
fix it?**

A: GCS bucket names are globally unique across *all* of GCS, not just your project — the
placeholder-derived name almost certainly collided with someone else's existing bucket
(or a leftover bucket from a previous failed run in the same project). Fix: pick a
genuinely unique name (commonly `<project-id>-tf-state`, since project IDs are themselves
globally unique), update both `var.state_bucket` (via `terraform.tfvars`) and the literal
`bucket` value in the `backend "gcs"` block to match, then re-run `init`/`plan`/`apply`.
If it's actually a leftover from a previous failed CI run in *your own* project, `terraform
import` the existing bucket instead of renaming, so you don't orphan it.

---

**Scenario 8: Your team already has a VPC network created by hand in the Cloud Console
months ago, and now wants it managed by Terraform going forward. Walk through bringing it
under management safely.**

A: (1) Write a `google_compute_network` resource block in `.tf` matching the real
network's current configuration exactly (name, `auto_create_subnetworks`,
`routing_mode`) — get this from `gcloud compute networks describe`. (2) Run
`terraform import google_compute_network.main projects/PROJECT/global/networks/NETWORK_NAME`.
(3) Run `terraform plan` — it should show **no changes**; if it shows a diff, your
resource block doesn't fully match reality yet, and you should adjust the `.tf` (not force
an apply) until the plan is clean. (4) Only after a clean plan should the team start
treating this resource as Terraform-managed and stop changing it by hand in the Console.

---

**Scenario 9: Your GCP bill spiked unexpectedly, and you trace it to the GKE node pool
scaling to its maximum far more often than expected. Using this repo's variables, how do
you both diagnose and fix it?**

A: Diagnose first, don't just lower the ceiling blindly: check `gcloud container
operations list` and cluster autoscaler events/logs to see what's driving scale-up — a
genuine traffic increase, or a misconfigured workload (e.g. a Deployment with an
inflated replica count or overly generous resource requests forcing more nodes than
necessary). If it's the latter, fix the workload's resource requests/replica count first
— that's the actual root cause. Separately, `var.max_node_count` (currently `3` in this
use case) is exactly the safety net that capped the damage here — the fact that it
capped at 3 nodes rather than scaling unbounded is the ceiling doing its job; the real
fix is investigating *why* it needed to scale that high, and adjusting `max_node_count`
deliberately (with cost modeling) if the higher ceiling turns out to be genuinely
necessary, not just leaving it uninvestigated at whatever value stopped the bleeding.

---

**Scenario 10: A new engineer meant to run `terraform destroy` against a `dev`
environment but accidentally ran it against `prod` (same repo, different backend
config they had checked out). What should have prevented this, and what do you do
immediately after?**

A: What should have prevented it: production infrastructure should require
`deletion_protection = true` on anything destructive-by-mistake (this repo's use case
deliberately uses `false` because it's a learning sandbox — the opposite choice is correct
for prod), separate GCP projects (not just separate backend prefixes) per environment so
credentials themselves are scoped and can't reach prod by accident, and a CI-gated apply
process (per the pipeline design in the advanced questions) so destructive operations
against prod require explicit, reviewed approval rather than being one local CLI command
away. Immediately after: stop — don't run anything else against that backend. Check
`terraform show`/state to see exactly what was destroyed. If any resource had
`deletion_protection = true`, it will have survived — everything else needs to be
recreated from the `.tf` config (`terraform apply`) and, for anything stateful (a
database, persistent volumes), restored from the most recent backup, since Terraform can
recreate *infrastructure* but not *data* that lived inside it.
