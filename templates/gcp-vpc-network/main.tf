# =============================================================================
# TEMPLATE: GCP VPC network with a custom subnet, following GCP best practices
# =============================================================================
# What this creates: a custom-mode VPC (no auto-created subnets), one regional
# subnet with Private Google Access enabled, and two firewall rules — one
# allowing internal traffic within the subnet, one allowing SSH only from
# Google's Identity-Aware Proxy range (not the whole internet).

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

resource "google_compute_network" "vpc" {
  name = var.network_name

  # Best practice: false. Auto mode creates one subnet per region
  # automatically with predictable CIDRs — convenient for a demo, but it
  # gives you no control over IP ranges and tends to sprawl unused subnets
  # across every GCP region. Custom mode means you explicitly define only
  # the subnets you need.
  auto_create_subnetworks = false

  routing_mode = "REGIONAL" # cheaper default; use "GLOBAL" only if you
  # need routes to be visible across all regions
}

resource "google_compute_subnetwork" "subnet" {
  name          = var.subnet_name
  ip_cidr_range = var.subnet_cidr
  region        = var.region
  network       = google_compute_network.vpc.id
  project       = var.project_id

  # Lets VMs/GKE nodes without external IPs still reach Google APIs
  # (Cloud Storage, Artifact Registry, etc.) over Google's private backbone
  # instead of requiring a public IP or a NAT gateway just for that traffic.
  private_ip_google_access = true
}

resource "google_compute_firewall" "allow_internal" {
  name    = "${var.network_name}-allow-internal"
  network = google_compute_network.vpc.id
  project = var.project_id

  # Deny-by-default is GCP's implicit default for ingress; this rule opens
  # traffic only between resources inside this VPC's own subnet range, not
  # from the internet.
  allow {
    protocol = "tcp"
  }
  allow {
    protocol = "udp"
  }
  allow {
    protocol = "icmp"
  }

  source_ranges = [var.subnet_cidr]
}

resource "google_compute_firewall" "allow_ssh_iap" {
  name    = "${var.network_name}-allow-ssh-iap"
  network = google_compute_network.vpc.id
  project = var.project_id

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  # 35.235.240.0/20 is Google's fixed range for Identity-Aware Proxy
  # TCP forwarding. Restricting SSH ingress to only this range (instead of
  # 0.0.0.0/0) means SSH access requires going through IAP — which enforces
  # your GCP IAM policy and logs every connection — rather than exposing
  # port 22 directly to the internet.
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["allow-ssh-iap"]
}
