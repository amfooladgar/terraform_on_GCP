# =============================================================================
# OUTPUTS — values exposed after `terraform apply`
# =============================================================================
# Outputs serve two audiences: a human running `terraform output` to see
# what got deployed, and other automation (CI/CD scripts, other Terraform
# configs via `terraform_remote_state`, wrapper tooling) that needs to
# consume these values programmatically instead of hardcoding them.
#
# Note what's notably absent: nothing here exposes the cluster's endpoint,
# CA certificate, or any other value needed to actually `kubectl` into the
# cluster. Kubeconfig generation in this repo is currently done separately
# (see the top-level kubeconfig file, produced via `gcloud container
# clusters get-credentials`) rather than via Terraform outputs — a common
# gap worth closing with a `google_container_cluster.primary.endpoint`
# output in a real project. See docs/tutorial/06-variables-outputs-locals-types.md.

output "project_id" {
  value = var.project_id
  # Echoes back which project was targeted. Useful for scripts that run
  # `terraform apply` against multiple projects/environments and need to
  # confirm (or log) which one they just touched.
}

output "state_bucket" {
  value = var.state_bucket
  # Surfaces the bucket name so it doesn't have to be independently
  # remembered/hardcoded elsewhere (e.g. in a script that also needs to
  # `gsutil ls` the state bucket for debugging).
}

output "cluster_name" {
  value = var.cluster_name
  # Consumed by anything that needs to reference the cluster after the
  # fact without re-deriving the name — e.g. a CI/CD step running
  # `gcloud container clusters get-credentials $(terraform output -raw
  # cluster_name)` to fetch kubeconfig, or a downstream Terraform config
  # reading this one's state via `terraform_remote_state` to deploy
  # Kubernetes resources into the same cluster.
}

output "k8s_version" {
  value = var.k8s_version
  # Echoes the (currently unused — see variables.tf) intended Kubernetes
  # version. Exposed for consistency with the rest of the inputs and as a
  # forward-looking hook: once main.tf actually pins the cluster's version
  # from this variable, this output will reflect what's really running,
  # not just what was requested.
}

output "region" {
  value = var.region
  # Lets downstream consumers (scripts, other Terraform configs) target
  # the same region without re-reading variables.tf or duplicating the
  # value — e.g. to compute an Artifact Registry image path
  # (REGION-docker.pkg.dev/...) in a CI pipeline.
}
