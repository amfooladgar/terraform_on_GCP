# 03 — Remote State with a GCS Backend

**What you'll learn:** what Terraform state is and why it exists, why local state
doesn't scale past one person, and how this use case's GCS backend and state bucket work
together — including the bootstrapping chicken-and-egg problem you'll hit the first time
you set this up for real.

## What state is, and why Terraform needs it

Terraform's job is to compare "what you've declared" against "what actually exists" and
compute a diff. For that comparison it needs a record of what it created last time —
including provider-generated values your config never specified (e.g. a cluster's
auto-assigned endpoint IP). That record is the **state file**, a JSON document mapping
each resource address (`google_container_cluster.primary`) to its real-world attributes.

Without state, Terraform would have no way to know an existing GCP resource is "the one
it manages" versus something created by hand — every `plan` would either try to recreate
everything or need you to manually reconcile the world.

## Local state (the default) and why it doesn't scale

Run `terraform init` with no backend configured, and Terraform writes state to a plain
file, `terraform.tfstate`, in the working directory. That's fine solo, but breaks down
the moment more than one person or automated job might run Terraform against the same
infrastructure:

- **No locking** — two simultaneous `apply` runs can corrupt or silently overwrite each
  other's state
- **No sharing** — the state only exists on whoever's machine ran `apply` last; a
  teammate's `plan` has no idea what's real
- **Easy to lose** — a deleted laptop or an accidental `rm` loses Terraform's only record
  of what it's managing (the *real* cloud resources still exist, but Terraform can no
  longer track or safely modify them)

## This use case's remote state setup

Two things work together in
[`use-cases/gke-artifact-registry/main.tf`](../../use-cases/gke-artifact-registry/main.tf):

### The state bucket (a resource Terraform manages)

```hcl
resource "google_storage_bucket" "state" {
  name          = var.state_bucket
  location      = var.region
  project       = var.project_id
  storage_class = "STANDARD"
  force_destroy = true

  versioning {
    enabled = true
  }
}
```

- **`storage_class = "STANDARD"`** — state files are small and read/written on every
  `plan`/`apply`; STANDARD avoids the retrieval fees and latency of NEARLINE/COLDLINE,
  which are meant for infrequently-accessed data.
- **`force_destroy = true`** — lets `terraform destroy` remove this bucket even if it
  still holds objects. Fine for a learning repo you tear down freely; in production
  you'd typically leave this `false` so state history can't be destroyed by accident.
- **`versioning { enabled = true }`** — keeps every previous state version instead of
  overwriting in place. This is your recovery path if a bad `apply` writes corrupted or
  wrong state — without it, that mistake is unrecoverable.

### The backend block (how Terraform *uses* remote state)

```hcl
terraform {
  backend "gcs" {
    bucket      = "your-tf-state-bucket-name"
    prefix      = "terraform/state"
    credentials = "account.json"
  }
}
```

- **`bucket`** — must be a literal string matching the real bucket's name. It can't
  reference `var.state_bucket`, because **backend blocks cannot use variables, locals, or
  resource attributes at all** — Terraform needs to know where to find state *before* it
  has evaluated any of those, since the state itself might be what defines them.
- **`prefix`** — the "folder" inside the bucket for this specific config's state. One
  bucket can safely host many configs/environments, each under its own prefix, without
  collisions.
- **`credentials`** — repeated from the provider block for the same reason: backend
  initialization happens before provider/variable evaluation.
- **Locking is automatic** — GCS backends get free state locking using GCS's
  strongly-consistent writes, with no separate lock service to run (unlike some other
  backends that need one).

## The bootstrapping problem

Here's the catch: the `backend "gcs"` block points at a bucket that this *same config*
is supposed to create via `google_storage_bucket.state`. On a brand-new project, that
bucket doesn't exist yet — but the backend block needs it to exist to even run `terraform
init`. This is a genuine chicken-and-egg problem, and there's no way around it other than
breaking the cycle once:

1. **First time only**, create the bucket outside this config (either run
   `terraform apply` once with *no* backend block — pure local state — or create it
   directly with `gcloud storage buckets create gs://your-bucket --location=us-east1`).
2. Add/enable the `backend "gcs"` block and run `terraform init` — Terraform will offer to
   migrate your existing local state into the new remote backend.
3. From then on, this config is self-referential in a good way: it manages the very
   bucket that stores its own state, and every subsequent `apply` uses remote state
   automatically.

See [`use-cases/gke-artifact-registry/README.md`](../../use-cases/gke-artifact-registry/README.md)
for the exact commands.

## Check your understanding

1. Why can't the `backend "gcs"` block's `bucket` argument just be `var.state_bucket`?
2. What specific failure mode does `versioning { enabled = true }` protect against that
   an unversioned bucket wouldn't?
3. Walk through, in order, how you'd stand up remote state for this use case on a
   brand-new GCP project where the state bucket doesn't exist yet.

See [`docs/interview-prep/intermediate-questions.md`](../interview-prep/intermediate-questions.md)
and [`docs/cheatsheets/state-management.md`](../cheatsheets/state-management.md).

**Previous:** [02 — GCP Provider Configuration & Authentication Methods](./02-gcp-provider-and-auth.md)
**Next:** [04 — GKE Cluster & Managed Node Pools](./04-gke-cluster-and-node-pools.md)
