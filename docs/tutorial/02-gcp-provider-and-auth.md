# 02 — GCP Provider Configuration & Authentication Methods

**What you'll learn:** what a Terraform provider is, how the `provider "google"` block in
this repo's use case is configured, and the four ways to authenticate Terraform against
GCP — with a real comparison of when to use each.

## What a provider is

A provider is a plugin that translates Terraform's generic resource lifecycle (create,
read, update, delete) into calls against a specific API — here, the Google Cloud API.
Every `google_*` resource in this repo is implemented by the `hashicorp/google` provider,
declared implicitly by using it and pinned in `.terraform.lock.hcl` once you run
`terraform init`.

## The provider block in this use case

From [`use-cases/gke-artifact-registry/main.tf`](../../use-cases/gke-artifact-registry/main.tf):

```hcl
provider "google" {
  credentials = "account.json" # path to the service-account key file (gitignored)
  project     = var.project_id # every resource below defaults to this project
  region      = var.region     # every regional resource below defaults to this region
}
```

Three things this block does:

- **`credentials`** — how to authenticate (see below).
- **`project`** — the default GCP project for every resource that doesn't set its own
  `project` argument. (Several resources in this config, like the node pool and Artifact
  Registry repo, set `project = var.project_id` explicitly anyway — redundant here since
  it matches the provider default, but it makes each resource block correct even if
  copy-pasted into a config with a different provider default, and it's required for some
  resource types regardless.)
- **`region`** — same idea, for the default region.

## Authentication methods, compared

This use case picks method 1 because it's the most explicit for learning — you can open
the key file and see exactly what credential Terraform is using. Production setups almost
always prefer method 2 or 3.

### 1. Service-account key file (what this repo uses)

```hcl
credentials = "account.json"
```

A JSON file containing a private key, downloaded once from the GCP Console or via
`gcloud iam service-accounts keys create`. Terraform reads it directly.

- ✅ Simple to understand, works anywhere (laptop, CI, anywhere with the file)
- ❌ **Long-lived**: doesn't expire until manually revoked — a leaked key is a standing
  risk until someone notices and rotates it
- ❌ Must be excluded from version control (see [`../../.gitignore`](../../.gitignore)) —
  a secret sitting on disk is one `git add .` away from a permanent, hard-to-scrub leak
- ❌ Manual rotation and distribution — every new laptop/CI runner needs the file securely
  copied to it

### 2. Application Default Credentials (ADC)

```bash
gcloud auth application-default login
```

Then drop `credentials` from the provider block entirely — the provider falls back to
whatever `gcloud` cached locally (`~/.config/gcloud/application_default_credentials.json`).

- ✅ Nothing to store long-term in the project directory; ties auth to *you*, not a
  portable file
- ✅ Best default for individual local development
- ❌ Not suitable for CI/CD (there's no human to run an interactive `gcloud login`)

### 3. Workload Identity Federation

Lets an external identity provider (GitHub Actions' OIDC tokens, another cloud's IAM,
etc.) exchange a short-lived token for GCP credentials, impersonating a GCP service
account — **without ever generating or storing a key file at all**.

- ✅ No long-lived secret exists anywhere, ever — nothing to leak, nothing to rotate
- ✅ The modern standard for CI/CD pipelines (e.g. GitHub Actions → GCP)
- ❌ More setup: requires configuring a Workload Identity Pool and Provider in GCP once,
  upfront

### 4. Attached service account (metadata-server credentials)

When Terraform runs *inside* GCP already (a GCE VM, Cloud Build, GKE with Workload
Identity), the environment can query the instance metadata server for credentials
automatically — again, no key file.

- ✅ Zero credential management for workloads running natively on GCP
- ❌ Only applicable when Terraform itself executes inside GCP infrastructure

## How to switch this use case to ADC

To move from the key file to ADC for local development:

1. Run `gcloud auth application-default login`
2. Remove the `credentials = "account.json"` line from `provider "google" { }`
3. **Also update the `backend "gcs" { credentials = "account.json" }` line** — as noted in
   `main.tf`'s comment on that block, the backend authenticates separately from the
   provider and needs its own `credentials` line removed too
4. Re-run `terraform init` to pick up the new auth path

## Check your understanding

1. Why does the `backend "gcs"` block need its own `credentials` argument even though the
   `provider "google"` block already has one?
2. Rank the four auth methods above from "most convenient for a solo learner" to "most
   appropriate for a production CI/CD pipeline," and explain the switch point.
3. What's the concrete risk difference between a leaked service-account key file and a
   leaked Workload Identity Federation setup?

See [`docs/interview-prep/basic-questions.md`](../interview-prep/basic-questions.md) and
[`docs/interview-prep/intermediate-questions.md`](../interview-prep/intermediate-questions.md)
for more.

**Previous:** [01 — Terraform Fundamentals & HCL Basics](./01-terraform-fundamentals.md)
**Next:** [03 — Remote State with a GCS Backend](./03-remote-state-gcs-backend.md)
