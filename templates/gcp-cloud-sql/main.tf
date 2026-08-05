# =============================================================================
# TEMPLATE: Cloud SQL (PostgreSQL) instance, database, and user
# =============================================================================
# What this creates: a Cloud SQL instance with automated backups and
# deletion protection on by default, a database, and a user with a
# randomly-generated password (never hardcoded, never logged in plaintext
# in the config itself).

terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

resource "random_password" "db_password" {
  length  = 24
  special = true
  # Generated once and stored in state (see docs/interview-prep/advanced-questions.md,
  # Q10, on why `sensitive` doesn't remove it from state) — restrict state
  # bucket IAM accordingly. For production, prefer generating this via GCP
  # Secret Manager instead and referencing it, so rotation doesn't require
  # a Terraform apply.
}

resource "google_sql_database_instance" "default" {
  name             = var.instance_name
  project          = var.project_id
  region           = var.region
  database_version = var.database_version

  # Guards against accidental `terraform destroy` taking out a real
  # database. Unlike this repo's learning-oriented GKE use case (which sets
  # deletion_protection = false deliberately), a database template defaults
  # to true — data loss from an accidental destroy is categorically worse
  # than losing a stateless cluster you can just recreate.
  deletion_protection = true

  settings {
    tier = var.tier # machine size, e.g. "db-f1-micro" (shared-core, cheap,
    # fine for dev) vs "db-custom-2-8192" (dedicated, prod)

    backup_configuration {
      enabled                        = true
      point_in_time_recovery_enabled = true # lets you restore to any
      # point in time, not just a
      # daily backup snapshot
    }

    ip_configuration {
      # ipv4_enabled defaults to true (public IP). For production, prefer
      # attaching to a private VPC (see templates/gcp-vpc-network) via
      # `private_network` and setting ipv4_enabled = false, so the database
      # is never reachable from the public internet at all.
      ipv4_enabled = true

      dynamic "authorized_networks" {
        for_each = var.authorized_networks
        content {
          name  = authorized_networks.value.name
          value = authorized_networks.value.cidr
        }
      }
    }
  }
}

resource "google_sql_database" "default" {
  name     = var.database_name
  project  = var.project_id
  instance = google_sql_database_instance.default.name
}

resource "google_sql_user" "default" {
  name     = var.db_user
  project  = var.project_id
  instance = google_sql_database_instance.default.name
  password = random_password.db_password.result
}
