# This Repo, Explained Line by Line

A guided walkthrough of
[`use-cases/gke-artifact-registry/`](../use-cases/gke-artifact-registry/) — the same code
the inline comments in `main.tf` already explain block-by-block, but read here as one
continuous narrative: not just *what each line does*, but *what order things happen in*
and *why the file is organized the way it is*. Read this once top to bottom; use the
tutorials in [`docs/tutorial/`](../docs/tutorial/) when you want to go deep on one
specific piece.

All line numbers below refer to the files as they exist in
[`use-cases/gke-artifact-registry/`](../use-cases/gke-artifact-registry/) at the time of
writing.

## The shape of the file, before the details

`main.tf` has six blocks, in this order:

| Lines | Block | Role |
| --- | --- | --- |
| 52-56 | `provider "google"` | how Terraform authenticates to GCP |
| 71-92 | `google_storage_bucket.state` | where state *will* live |
| 119-125 | `terraform { backend "gcs" }` | tells Terraform to actually *use* that bucket for its own state |
| 133-160 | `google_container_cluster.primary` | the GKE control plane |
| 165-233 | `google_container_node_pool.primary_nodes` | the worker VMs |
| 240-257 | `google_artifact_registry_repository.default` | container image storage |
| 281-297 | `google_artifact_registry_repository_iam_binding.default` | who can push to it |

Notice this is **not** the order Terraform actually creates things in — that's decided by
the dependency graph (references between blocks), not file order. It's ordered instead
for *reading*: auth, then state, then compute, then image storage, then access — roughly
the order you'd explain this system out loud to someone new to it.

## Reading order 1: how you'd authenticate and where state goes

**Lines 52-56** — the `provider "google"` block. Three arguments, each doing something
different: `credentials` says *how* to authenticate (a key file — see
[`docs/tutorial/02-gcp-provider-and-auth.md`](../docs/tutorial/02-gcp-provider-and-auth.md)
for the three better alternatives), `project` and `region` set defaults every resource
below inherits unless it overrides them.

**Lines 71-92** — `google_storage_bucket.state`. Read this as "infrastructure for
Terraform itself," not part of the application stack. The `versioning` block
(lines 85-91) is the detail worth internalizing: it's what makes a bad state write
recoverable instead of catastrophic.

**Lines 119-125** — the `backend "gcs"` block, immediately after the bucket resource on
purpose — they're conceptually one idea split into two blocks. The critical thing to
notice reading these two side by side: line 121's `bucket` value is a **literal string**,
not `var.state_bucket`, even though line 72 uses the variable. That's not an
inconsistency — it's because backend blocks are evaluated before Terraform can read
variables at all. See
[`docs/tutorial/03-remote-state-gcs-backend.md`](../docs/tutorial/03-remote-state-gcs-backend.md)
for the full bootstrapping story this implies.

## Reading order 2: the compute layer

**Lines 133-160** — the cluster. Three things happen here, and the order in the file
mirrors a real decision process: first, remove the pool GKE would give you for free
(line 144, `remove_default_node_pool = true`) — because the next block is going to define
a better one by hand. Second, satisfy the API's requirement for an `initial_node_count`
even though that pool is about to disappear (line 152). Third, decide whether this
cluster can be destroyed by accident (line 159, `deletion_protection = false` — a choice
that would flip to `true` the moment this stopped being a learning repo).

**Lines 165-233** — the node pool, the longest block in the file, because it's where
almost every cost/security/reliability decision in this whole use case actually lives:

- Line 168: `cluster = google_container_cluster.primary.name` — the one line that tells
  Terraform "build the cluster first." Everything else about ordering is inferred from
  this single reference.
- Lines 183-186: exactly two OAuth scopes, deliberately minimal — see
  [`docs/tutorial/04-gke-cluster-and-node-pools.md`](../docs/tutorial/04-gke-cluster-and-node-pools.md)
  for why wider scopes here would be a real security smell, not just style.
- Line 194: `preemptible = var.preemptible` — the single biggest cost lever in this whole
  config, worth roughly 60-91% of the compute bill.
- Lines 220-232: the autoscaling floor and ceiling — read these as "the two numbers that
  bound this use case's worst-case idle cost and worst-case runaway cost," not just as
  Kubernetes plumbing.

## Reading order 3: where images live, and who can put them there

**Lines 240-257** — the Artifact Registry repository. The one detail worth pausing on:
line 243's `repository_id` says "cloud-run-artifact-registry," but nothing about the
repository is actually Cloud-Run-specific — it's just a name inherited from how this
example originally got written, and the same repository happily serves the GKE cluster
defined right above it. A reminder that resource *names* in real repos often lag behind
what the resource actually does.

**Lines 281-297** — the IAM binding, the last block in the file because it's the last
step in the story: "given a registry exists, who's allowed to push to it." The choice of
`_iam_binding` here (as opposed to `_iam_member` or `_iam_policy`) is the single most
interview-relevant design decision in this entire file — see
[`docs/tutorial/05-artifact-registry.md`](../docs/tutorial/05-artifact-registry.md) and
[`docs/interview-prep/intermediate-questions.md`](../docs/interview-prep/intermediate-questions.md)
Q7 for why.

## `variables.tf`: the inputs, and two intentional loose ends

Every variable in
[`variables.tf`](../use-cases/gke-artifact-registry/variables.tf) maps to something used
above — with two deliberate exceptions worth knowing about *because* they're realistic,
not despite it:

- `service_name` (declared, never referenced) — a stand-in for the kind of variable that
  outlives the code that once used it, which happens constantly in real infrastructure
  repos as they evolve.
- `k8s_version` (declared, never referenced, and its `1.28` default is a bare number
  against a `string`-typed variable) — the cluster resource never pins a Kubernetes
  version, so GKE picks one from the release channel instead. Both quirks are explained
  in full in
  [`docs/tutorial/06-variables-outputs-locals-types.md`](../docs/tutorial/06-variables-outputs-locals-types.md).

## `output.tf`: what you get back, and one notable gap

Every output in [`output.tf`](../use-cases/gke-artifact-registry/output.tf) just echoes
an input variable back — useful for scripts, but notice what's *not* there: nothing
exposes the cluster's API endpoint or credentials, so `terraform output` alone can't get
you `kubectl` access. That's a real, honest gap in this use case (not a mistake to fix
silently) — see the comment at the top of `output.tf` and
[`docs/tutorial/06-variables-outputs-locals-types.md`](../docs/tutorial/06-variables-outputs-locals-types.md)
for what a production version would add.

## Putting it together: what `terraform apply` actually does, in order

Given everything above, here's the real execution order Terraform derives from the
dependency graph (not the file's reading order):

1. **In parallel** (no dependency between them): the state bucket, the GKE cluster, and
   the Artifact Registry repository all start creating at once.
2. Once the cluster exists, the **node pool** starts (it references
   `google_container_cluster.primary.name`).
3. Once the Artifact Registry repository exists, the **IAM binding** starts (it
   references `google_artifact_registry_repository.default.name`).
4. The whole apply finishes once the slowest branch — almost always GKE cluster + node
   pool creation, which takes several minutes — completes.

Full command-by-command walkthrough of actually running this:
[`docs/tutorial/07-terraform-workflow.md`](../docs/tutorial/07-terraform-workflow.md).
