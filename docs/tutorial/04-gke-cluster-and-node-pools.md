# 04 — GKE Cluster & Managed Node Pools

**What you'll learn:** the split between a GKE cluster (control plane) and node pools
(worker VMs), why this use case removes GKE's default node pool, and how the autoscaling,
cost, and reliability settings on the node pool work.

## Control plane vs. node pool: two separate resources

GKE separates "the Kubernetes API server and its supporting components" (the **control
plane**, fully managed by Google — you never see or patch its VMs) from "the VMs that
actually run your pods" (**nodes**, grouped into **node pools** with a shared
machine type/config). Terraform models these as two resource types, and this use case
declares one of each.

## The cluster resource

From [`use-cases/gke-artifact-registry/main.tf`](../../use-cases/gke-artifact-registry/main.tf):

```hcl
resource "google_container_cluster" "primary" {
  name     = var.cluster_name
  location = var.region

  remove_default_node_pool = true
  initial_node_count       = var.min_node_count
  deletion_protection      = false
}
```

- **`remove_default_node_pool = true`** — GKE normally provisions a "default" node pool
  automatically alongside the cluster. This use case removes it in favor of the explicit
  `primary_nodes` pool below. Why bother? The default pool can't be fully customized
  in-place — separating cluster and node-pool resources gives full control over machine
  type, autoscaling bounds, and OAuth scopes, and lets you add, replace, or migrate node
  pools independently of the cluster's own lifecycle (e.g. rolling from one machine type
  to another with zero downtime by adding a new pool before removing the old one).
- **`initial_node_count = var.min_node_count`** — the GKE API requires this even when
  `remove_default_node_pool = true`, because it sizes the (about-to-be-deleted) default
  pool during the brief window before removal. The number barely matters functionally
  since that pool is deleted right after creation; it's reused from `var.min_node_count`
  here just to avoid introducing an extra magic number, not because it's the "real"
  minimum — that's enforced by the node pool's own `autoscaling` block, below.
- **`deletion_protection = false`** — without this, Terraform (and the GKE API) refuses
  to destroy the cluster as a safety net. `false` here because this use case is meant to
  be spun up and torn down freely while learning; flip to `true` for any cluster running
  real workloads, so a `terraform destroy` typo can't take out production.
- **`location = var.region`** (not a zone) — this makes it a **regional** cluster, which
  replicates the control plane across multiple zones in the region for high availability.
  A **zonal** cluster (passing a zone, like `us-east1-b`, to `location` instead) is
  cheaper and simpler but has a single-zone control plane — an outage in that zone takes
  the API server down with it.

## The node pool resource

```hcl
resource "google_container_node_pool" "primary_nodes" {
  name     = "primary-nodes"
  location = var.region
  cluster  = google_container_cluster.primary.name
  node_count = 1
  project  = var.project_id

  node_config {
    oauth_scopes = [
      "https://www.googleapis.com/auth/logging.write",
      "https://www.googleapis.com/auth/monitoring",
    ]
    preemptible  = var.preemptible
    machine_type = var.machine_type
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  autoscaling {
    min_node_count = var.min_node_count
    max_node_count = var.max_node_count
  }
}
```

- **`cluster = google_container_cluster.primary.name`** — an implicit dependency.
  Terraform sees this reference and automatically creates the cluster first, then
  attaches this pool — no explicit `depends_on` needed.
- **`oauth_scopes`** — controls what GCP APIs the node's *default service account* can
  call from inside the VM (distinct from Kubernetes RBAC, which governs in-cluster
  permissions). Only `logging.write` and `monitoring` are granted — enough for nodes to
  ship logs/metrics to Cloud Operations. Deliberately **not** the broad `cloud-platform`
  scope: workloads that need other GCP API access (e.g. pods pushing images to Artifact
  Registry) should use **Workload Identity** with a dedicated, narrowly-scoped service
  account instead of inheriting broad node-wide access.
- **`preemptible = var.preemptible`** — preemptible (and the newer Spot) VMs cost roughly
  60-91% less than standard VMs, in exchange for GCP being able to reclaim them with only
  30 seconds' notice and a hard 24-hour max lifetime. A good fit for stateless,
  horizontally-scaled, fault-tolerant workloads (most things running on Kubernetes); a
  poor fit for anything that can't tolerate sudden node loss without built-in redundancy
  (e.g. a single-replica stateful service).
- **`management.auto_repair`** — GKE automatically recreates nodes that fail repeated
  health checks; reduces manual toil with no real downside for stateless nodes.
- **`management.auto_upgrade`** — GKE automatically applies Kubernetes version upgrades to
  nodes, tracking the cluster's release channel. Convenient here; production clusters with
  strict change windows often disable this and upgrade on a controlled schedule instead.
- **`autoscaling.min_node_count` / `max_node_count`** — the pool scales between these
  bounds based on pending (unschedulable) pod resource requests. A `min` above 0 keeps
  nodes always warm (faster scheduling, a small cost floor); `max` caps worst-case spend
  from a runaway autoscale event, like a misconfigured Deployment requesting far more
  replicas than intended.

## Check your understanding

1. Why remove the GKE default node pool instead of just configuring it directly?
2. What's the actual risk `preemptible = true` introduces, and what kind of workload
   should avoid it?
3. `oauth_scopes` only grants `logging.write` and `monitoring` — if a pod running on this
   cluster needs to call the Artifact Registry API, what's the *recommended* mechanism
   instead of widening these scopes?

See [`docs/interview-prep/intermediate-questions.md`](../interview-prep/intermediate-questions.md)
and [`docs/interview-prep/advanced-questions.md`](../interview-prep/advanced-questions.md).

**Previous:** [03 — Remote State with a GCS Backend](./03-remote-state-gcs-backend.md)
**Next:** [05 — Artifact Registry & Container Management](./05-artifact-registry.md)
