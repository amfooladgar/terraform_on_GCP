# =============================================================================
# VARIABLES — every input this use case accepts
# =============================================================================
# All defaults below are PLACEHOLDERS, safe to commit. For a real deployment,
# override project_id, state_bucket, and (optionally) the rest via a
# gitignored terraform.tfvars — see terraform.tfvars.example in this
# directory. Covered in depth in docs/tutorial/06-variables-outputs-locals-types.md.

variable "project_id" {
  type    = string
  default = "your-gcp-project-id"
  # Which GCP project every resource in main.tf gets created in. No
  # validation block here on purpose: GCP project IDs have their own format
  # rules (6-30 chars, lowercase letters/digits/hyphens, must start with a
  # letter) enforced by the API itself — Terraform will fail fast with a
  # clear error if this is wrong, so a duplicate `validation` block would
  # just be maintenance overhead for no real safety gain.
}

variable "region" {
  type    = string
  default = "us-east1"
  # Used for every regional resource: the state bucket's location, the GKE
  # cluster/node pool location, and the Artifact Registry location. Keeping
  # one shared region variable (instead of per-resource regions) is a
  # deliberate simplification — it means state, compute, and images are
  # always co-located, which minimizes cross-region egress cost and latency.
  # A more advanced setup might split this into region + zone variables for
  # zonal (single-zone, cheaper, less available) vs regional (multi-zone,
  # more expensive, HA) cluster placement — this use case uses a regional
  # cluster by passing a region (not a zone) to `location` in main.tf.
}

variable "state_bucket" {
  type    = string
  default = "your-tf-state-bucket-name"
  # Name of the GCS bucket that stores both (a) the actual bucket resource
  # this use case creates AND (b) is referenced (as a hardcoded literal,
  # not this variable — see the comment on the `backend "gcs"` block in
  # main.tf) as where Terraform's own state file lives. Bucket names are
  # globally unique across ALL of GCS, not just your project, so the
  # placeholder here will need to become something genuinely unique
  # (e.g. "<your-project-id>-tf-state") before it will actually create.
}

variable "cluster_name" {
  type    = string
  default = "learning-hub-gke-cluster"
  # Display name of the GKE cluster, used in `gcloud container clusters
  # list`, the Cloud Console, and as the `cluster` argument the node pool
  # resource references. No functional constraints beyond GKE's own naming
  # rules (lowercase alphanumeric + hyphens, max 40 chars).
}

variable "service_name" {
  type    = string
  default = "sample-app"
  # Reserved for the application/service this infrastructure will host —
  # e.g. as a label or a Cloud Run/Kubernetes service name in a future
  # extension of this use case. NOT currently referenced by any resource
  # in main.tf. Left in deliberately (rather than deleted) as an example of
  # something you'll encounter often in real repos: unused variables that
  # accumulate as infrastructure evolves. `terraform validate` will not
  # warn about this — catching genuinely-dead variables is a code-review
  # concern, not something Terraform enforces for you.
}

variable "k8s_version" {
  type    = string
  default = 1.28
  # Intended to pin the GKE cluster's Kubernetes version (e.g. passed to
  # `min_master_version` on the cluster resource), but main.tf does not
  # currently reference it — the cluster resource omits a version entirely,
  # which means GKE picks a default from the cluster's release channel
  # instead. Two things worth noticing as a learning example:
  #   1. This variable is declared but unused, same caveat as service_name.
  #   2. The default (1.28) is written as a bare number even though `type`
  #      is `string` — Terraform auto-converts it, so `terraform validate`
  #      won't complain, but writing it as `"1.28"` would be clearer and
  #      avoid relying on the implicit conversion.
}

variable "min_node_count" {
  type    = number
  default = 1
  # Floor for the node pool's autoscaler (see the `autoscaling` block in
  # main.tf) — also reused for the cluster resource's `initial_node_count`,
  # see the comment there for why. 1 keeps a small always-on footprint
  # instead of scaling to zero, trading a small idle cost for zero
  # cold-start delay when the first workload lands.
}

variable "max_node_count" {
  type    = number
  default = 3
  # Ceiling for the node pool's autoscaler. Caps worst-case spend from
  # runaway autoscaling (e.g. a misconfigured Deployment requesting far
  # more replicas than intended) at 3 nodes' worth of compute.
}

variable "machine_type" {
  type    = string
  default = "e2-standard-2"
  # e2-standard-2 = 2 vCPU / 8 GB RAM. The E2 family is GCP's
  # cost-optimized general-purpose line — a sensible default for a
  # learning cluster or low-traffic workload. Swap for N2/N2D/C2 machine
  # families for compute-heavy or latency-sensitive production workloads.
}

variable "preemptible" {
  type    = bool
  default = true
  # See the detailed cost/availability tradeoff comment on `preemptible`
  # in main.tf's node_config block. true is right for this learning use
  # case (minimize cost); set false for workloads that can't tolerate
  # nodes disappearing with 30 seconds' notice.
}
