# =============================================================================
# TEMPLATE: Production-shaped GKE — dedicated VPC-native, private cluster,
# Workload Identity, Shielded nodes
# =============================================================================
# This intentionally goes further than use-cases/gke-artifact-registry/,
# which is written to be the simplest possible teaching example. This
# template shows what changes once you're building for production:
#   - a dedicated VPC-native network (not the project default network)
#   - a private cluster (nodes have no public IPs)
#   - Workload Identity (pods authenticate as GCP service accounts without
#     any node-wide OAuth scopes or key files)
#   - Shielded GKE nodes (secure boot + integrity monitoring)
#   - deletion_protection = true (opposite default from the learning use
#     case, deliberately — see the comment on that resource for why)

terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

# -----------------------------------------------------------------------------
# NETWORK — dedicated VPC-native network with secondary ranges for pods/services
# -----------------------------------------------------------------------------
resource "google_compute_network" "vpc" {
  name                    = var.network_name
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "subnet" {
  name          = var.subnet_name
  ip_cidr_range = var.subnet_cidr
  region        = var.region
  network       = google_compute_network.vpc.id
  project       = var.project_id

  private_ip_google_access = true

  # VPC-native clusters (as opposed to the older "routes-based" networking
  # mode) allocate pod and service IPs from these dedicated secondary
  # ranges rather than from routes — required for several GKE features
  # (Workload Identity among them) and now GKE's strongly recommended
  # default.
  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = var.pods_cidr
  }
  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = var.services_cidr
  }
}

# -----------------------------------------------------------------------------
# GKE CLUSTER — private, VPC-native, Workload Identity enabled
# -----------------------------------------------------------------------------
resource "google_container_cluster" "primary" {
  name     = var.cluster_name
  location = var.region
  project  = var.project_id

  network    = google_compute_network.vpc.id
  subnetwork = google_compute_subnetwork.subnet.id

  networking_mode = "VPC_NATIVE"
  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  private_cluster_config {
    enable_private_nodes = true # nodes get no public IP — reachable only
    # from inside the VPC (or via
    # Cloud NAT for outbound internet access,
    # not included in this template)
    enable_private_endpoint = false # false: the cluster's control-plane
    # endpoint is still reachable from
    # the public internet by IP (subject
    # to master_authorized_networks below);
    # true would make even kubectl access
    # require being inside the VPC (e.g.
    # via a bastion or Cloud VPN)
    master_ipv4_cidr_block = var.master_ipv4_cidr_block
  }

  master_authorized_networks_config {
    dynamic "cidr_blocks" {
      for_each = var.master_authorized_networks
      content {
        cidr_block   = cidr_blocks.value.cidr
        display_name = cidr_blocks.value.name
      }
    }
  }

  workload_identity_config {
    # Lets Kubernetes service accounts impersonate GCP service accounts
    # directly (via an IAM binding, see templates/gcp-iam-service-account's
    # README) instead of nodes needing broad OAuth scopes that every pod on
    # the node inherits. This is the production alternative referenced
    # throughout docs/tutorial/04-gke-cluster-and-node-pools.md's oauth_scopes
    # comment.
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  remove_default_node_pool = true
  initial_node_count       = 1

  # Opposite default from use-cases/gke-artifact-registry/ (which sets this
  # false deliberately, being a learning/demo repo). A template meant as a
  # production starting point defaults to protecting against an accidental
  # `terraform destroy`.
  deletion_protection = true
}

# -----------------------------------------------------------------------------
# NODE POOL — Shielded VMs, Workload Identity metadata mode, autoscaling
# -----------------------------------------------------------------------------
resource "google_container_node_pool" "primary_nodes" {
  name     = "${var.cluster_name}-nodes"
  location = var.region
  cluster  = google_container_cluster.primary.name
  project  = var.project_id

  node_config {
    machine_type = var.machine_type
    preemptible  = var.preemptible

    # Minimum scopes, same reasoning as the learning use case — real API
    # access for workloads comes from Workload Identity, not node scopes.
    oauth_scopes = [
      "https://www.googleapis.com/auth/logging.write",
      "https://www.googleapis.com/auth/monitoring",
    ]

    # Required for pods to actually use Workload Identity — without
    # GKE_METADATA mode, the node's metadata server still serves the
    # node's own identity to pods instead of brokering per-pod identity.
    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true # blocks unsigned/tampered boot components
      enable_integrity_monitoring = true # alerts on boot-time integrity violations
    }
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
