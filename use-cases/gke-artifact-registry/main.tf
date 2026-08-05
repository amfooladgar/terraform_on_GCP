# =============================================================================
# USE CASE: GKE cluster + Artifact Registry on GCP, with GCS remote state
# =============================================================================
#
# What this deploys:
#   1. A GCS bucket used to store Terraform's own remote state (chicken-and-egg
#      caveat explained below).
#   2. A GKE (Google Kubernetes Engine) cluster with a single, custom-managed
#      autoscaling node pool (the GKE-provided default pool is removed).
#   3. An Artifact Registry Docker repository to hold container images.
#   4. An IAM binding granting a CI/CD service account permission to push
#      images to that repository.
#
# Why these four things live together: this is the minimal, realistic shape
# of "build a container, push it, run it on GKE" — the most common on-ramp
# to Kubernetes on GCP. See architecture.md in this directory for a diagram
# of how the pieces relate.
#
# Everything in this file uses GENERIC placeholder values (project IDs,
# bucket names, service account emails). Copy terraform.tfvars.example to
# terraform.tfvars and fill in your real values before running this — see
# README.md in this directory for the full walkthrough.
#
# Tutorials that walk through this file line-by-line:
#   docs/tutorial/02-gcp-provider-and-auth.md   (provider block)
#   docs/tutorial/03-remote-state-gcs-backend.md (state bucket + backend block)
#   docs/tutorial/04-gke-cluster-and-node-pools.md (cluster + node pool)
#   docs/tutorial/05-artifact-registry.md        (registry + IAM binding)
# =============================================================================

# -----------------------------------------------------------------------------
# PROVIDER
# -----------------------------------------------------------------------------
# Tells Terraform which cloud API to talk to and how to authenticate.
#
# Auth method used here: a downloaded service-account key file ("account.json",
# a JSON file with a private key). This is the most explicit method to learn
# with, but it's also the one to be most careful with in real projects:
#   - The key never expires on its own — if it leaks, it's valid until revoked.
#   - It must never be committed to git (see ../../.gitignore).
#
# Alternatives you'll meet in production, in order of preference:
#   1. Application Default Credentials (ADC) via `gcloud auth application-default
#      login` for local dev — nothing to store on disk long-term.
#   2. Workload Identity Federation — lets external systems (GitHub Actions,
#      other clouds) impersonate a GCP service account with short-lived
#      tokens, no key file at all. The modern default for CI/CD.
#   3. Attached service account + Workload Identity — when Terraform itself
#      runs *inside* GCP (e.g. Cloud Build, a GCE VM, GKE), the environment
#      already has credentials; no key file needed.
# See docs/tutorial/02-gcp-provider-and-auth.md for a full comparison.
provider "google" {
  credentials = "account.json" # path to the service-account key file (gitignored)
  project     = var.project_id # every resource below defaults to this project
  region      = var.region     # every regional resource below defaults to this region
}

# -----------------------------------------------------------------------------
# STATE STORAGE — GCS bucket that will hold Terraform's remote state file
# -----------------------------------------------------------------------------
# This is a real resource Terraform manages, but it's also *infrastructure
# for Terraform itself* (the backend block just below points at it). That's
# a genuine chicken-and-egg problem: on a brand new project this bucket must
# exist and be created (e.g. via `gcloud storage buckets create` or a one-off
# `terraform apply` using *local* state) before the `backend "gcs"` block
# below can be activated. Once the backend is active, this resource block
# becomes self-referential (Terraform manages the bucket that stores the
# state describing the bucket) — which is normal and fine long-term, but is
# the reason bootstrapping remote state is usually a separate, first step.
# See docs/tutorial/03-remote-state-gcs-backend.md.
resource "google_storage_bucket" "state" {
  name          = var.state_bucket
  location      = var.region
  project       = var.project_id
  storage_class = "STANDARD" # state files are tiny and read/written often;
  # STANDARD (vs NEARLINE/COLDLINE) avoids retrieval
  # fees and latency — cost is negligible either way
  # at this size, so optimize for access speed.
  force_destroy = true # allows `terraform destroy` to delete this bucket
  # even if it still contains objects (state
  # versions). Convenient for a learning repo;
  # in production you'd usually leave this false
  # so nobody can accidentally destroy state history.

  versioning {
    enabled = true # keeps every previous state file version instead of
    # overwriting in place. This is what lets you recover
    # from a corrupted or bad state write — without it, a
    # bad `apply` can permanently lose track of your
    # real infrastructure.
  }
}

# -----------------------------------------------------------------------------
# BACKEND — where Terraform stores *this configuration's* state
# -----------------------------------------------------------------------------
# By default Terraform writes state to a local file (terraform.tfstate) in
# this directory. A "remote state" backend instead stores it in shared,
# durable storage — required the moment more than one person or one CI
# job might run Terraform against the same infrastructure, since local
# state can't be locked or shared safely.
#
# GCS backends get free locking (via a lock file GCS's consistency
# guarantees make safe) — no separate lock service needed, unlike some
# other backends.
#
# `prefix` is the "folder" inside the bucket where this config's state
# lives. Using a prefix (rather than one bucket = one state) lets a single
# state bucket safely host multiple Terraform configs/environments, each
# under its own prefix, without collisions.
#
# NOTE: `credentials` is repeated here even though the `provider` block
# above already has it. This isn't redundancy — backend initialization
# happens *before* Terraform has evaluated providers or variables (it's
# how Terraform knows where to even look for state before it can plan
# anything). Backend blocks also cannot reference variables, locals, or
# resource attributes — every value here must be a literal, which is why
# the bucket name is typed out again instead of reusing var.state_bucket.
terraform {
  backend "gcs" {
    bucket      = "your-tf-state-bucket-name" # must match var.state_bucket's real value — literal only, see note above
    prefix      = "terraform/state"
    credentials = "account.json"
  }
}

# -----------------------------------------------------------------------------
# GKE CLUSTER (control plane)
# -----------------------------------------------------------------------------
# This resource provisions only the GKE control plane (the managed
# Kubernetes API server, etcd, scheduler, etc.) — not the worker nodes.
# Workers come from the separate google_container_node_pool resource below.
resource "google_container_cluster" "primary" {
  name     = var.cluster_name
  location = var.region

  # GKE normally creates a "default" node pool automatically alongside the
  # cluster. We remove it and define our own node pool explicitly (below)
  # instead, because the default pool can't be fully customized in-place —
  # separating cluster and node-pool resources gives full control over
  # machine type, autoscaling, OAuth scopes, and lets us add/replace node
  # pools independently of the cluster's lifecycle (e.g. for a zero-downtime
  # node pool migration).
  remove_default_node_pool = true

  # Required by the GKE API even when remove_default_node_pool = true — it
  # sizes the (about-to-be-removed) default pool during creation. Since that
  # pool is deleted immediately after, the number itself barely matters, but
  # it must be >= 1. We reuse var.min_node_count so there's one fewer
  # magic number in the config, not because it's semantically the "real"
  # minimum (that's enforced by the node pool's own autoscaling block below).
  initial_node_count = var.min_node_count

  # If true, Terraform refuses to destroy this cluster (`terraform destroy`
  # or removing this resource block would error) as a safety net against
  # accidental deletion. Set to false here because this is a learning/demo
  # repo meant to be spun up and torn down freely. Flip to true for any
  # cluster running real workloads.
  deletion_protection = false
}

# -----------------------------------------------------------------------------
# GKE NODE POOL — the actual VMs that run your workloads
# -----------------------------------------------------------------------------
resource "google_container_node_pool" "primary_nodes" {
  name     = "primary-nodes"
  location = var.region
  cluster  = google_container_cluster.primary.name # implicit dependency:
  # Terraform creates the
  # cluster first, then
  # attaches this pool
  node_count = 1 # starting size; the
  # autoscaling block
  # below can grow/shrink
  # this at runtime
  project = var.project_id

  node_config {
    # OAuth scopes control what GCP APIs the node's default service account
    # can call *from inside the VM* (separate from Kubernetes RBAC, which
    # controls in-cluster permissions). We grant only what nodes themselves
    # need to operate:
    oauth_scopes = [
      "https://www.googleapis.com/auth/logging.write", # ship node/pod logs to Cloud Logging
      "https://www.googleapis.com/auth/monitoring",    # ship metrics to Cloud Monitoring
    ]
    # Deliberately NOT using the broad "cloud-platform" scope (full API
    # access) — that's an anti-pattern for node service accounts. Workloads
    # that need to call other GCP APIs (e.g. this cluster's pods pushing to
    # Artifact Registry) should use Workload Identity + a dedicated,
    # narrowly-scoped IAM service account instead of inheriting node-wide
    # access. See docs/interview-prep/advanced-questions.md.

    preemptible = var.preemptible # Preemptible (and newer Spot) VMs cost
    # roughly 60-91% less than standard VMs,
    # in exchange for GCP being able to
    # reclaim them with only 30 seconds'
    # notice, and a hard 24-hour max
    # lifetime. Good fit for stateless,
    # horizontally-scaled, fault-tolerant
    # workloads (which is most things
    # running on Kubernetes); a poor fit
    # for anything that can't tolerate
    # sudden node loss without redundancy.

    machine_type = var.machine_type
  }

  management {
    auto_repair = true # GKE automatically re-creates nodes that fail
    # repeated health checks — reduces manual toil,
    # no real downside for stateless nodes.
    auto_upgrade = true # GKE automatically applies Kubernetes version
    # upgrades to nodes to track the cluster's release
    # channel. Convenient here; production clusters
    # with strict change windows often disable this
    # and upgrade on a controlled schedule instead.
  }

  autoscaling {
    # The pool scales node count between these two bounds based on pending
    # (unschedulable) pod resource requests. min_node_count > 0 keeps at
    # least this many nodes running at all times (fastest pod scheduling,
    # but a cost floor); 0 would let the pool scale all the way down when
    # idle, at the cost of a cold-start delay when load returns.
    min_node_count = var.min_node_count
    max_node_count = var.max_node_count # hard ceiling — caps worst-case
    # cost from a runaway autoscale
    # event (e.g. a buggy deployment
    # requesting far more replicas
    # than intended).
  }
}

# -----------------------------------------------------------------------------
# ARTIFACT REGISTRY — container image storage
# -----------------------------------------------------------------------------
# Artifact Registry is Google's current-generation package/image registry
# (successor to the older, now-deprecated Container Registry / gcr.io).
resource "google_artifact_registry_repository" "default" {
  project       = var.project_id
  location      = var.region
  repository_id = "cloud-run-artifact-registry" # becomes part of the image
  # push/pull path:
  # REGION-docker.pkg.dev/PROJECT/REPO_ID/IMAGE
  # Named for its original
  # Cloud Run use case, but
  # nothing here is Cloud
  # Run-specific — this same
  # repo can serve images to
  # the GKE cluster above too.
  format = "DOCKER" # Artifact Registry also supports MAVEN, NPM, PYPI,
  # APT, YUM, and generic formats in the same
  # service — DOCKER is what's needed to store
  # container images pulled by Cloud Run or GKE.
  description = "container image repository for this use case"
}

# -----------------------------------------------------------------------------
# IAM — grant push access to the CI/CD service account
# -----------------------------------------------------------------------------
# roles/artifactregistry.writer allows pushing (and pulling) images to/from
# this specific repository — it does NOT grant admin rights over the
# repository itself (e.g. it can't delete the repo or change its IAM
# policy). This is the minimum role a CI pipeline needs to publish images.
#
# Terraform offers three ways to manage IAM on a resource like this, and
# they do NOT mix safely:
#   - `_iam_binding` (used here): authoritative for ONE role — Terraform
#     will overwrite the member list for roles/artifactregistry.writer to
#     exactly match what's declared here, removing any members added
#     outside Terraform. Good default: predictable, drift-free for the
#     role you're managing.
#   - `_iam_member`: additive for one role + one member — safe to mix with
#     bindings managed elsewhere (e.g. by hand, or by another Terraform
#     config), since it only ever adds/removes its own single member.
#   - `_iam_policy`: authoritative for the ENTIRE IAM policy on the
#     resource, every role at once. The most powerful and the most
#     dangerous — applying it will remove any role/member not explicitly
#     listed, including ones you didn't mean to touch.
resource "google_artifact_registry_repository_iam_binding" "default" {
  repository = google_artifact_registry_repository.default.name
  location   = var.region
  role       = "roles/artifactregistry.writer"
  project    = var.project_id

  members = [
    # The service account a CI/CD pipeline (e.g. Cloud Build, GitHub
    # Actions via Workload Identity Federation) authenticates as when it
    # pushes newly built images here. Replace with your real service
    # account email in terraform.tfvars-derived values, or better yet,
    # manage this service account itself as a google_service_account
    # resource in Terraform (see templates/gcp-iam-service-account/)
    # instead of assuming it already exists.
    "serviceAccount:terraform-sa@your-gcp-project-id.iam.gserviceaccount.com"
  ]
}
