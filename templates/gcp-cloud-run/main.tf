# =============================================================================
# TEMPLATE: Cloud Run service (v2)
# =============================================================================
# What this creates: a Cloud Run service running a container image, with
# autoscaling bounds and, optionally, public (unauthenticated) invocation.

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

resource "google_cloud_run_v2_service" "default" {
  name     = var.service_name
  location = var.region
  project  = var.project_id

  # INGRESS_TRAFFIC_ALL is the default (reachable from the internet via the
  # Cloud Run URL). Restrict to INGRESS_TRAFFIC_INTERNAL_ONLY (VPC-internal
  # traffic only) or INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER for services
  # that should never be reachable directly from the public internet.
  ingress = "INGRESS_TRAFFIC_ALL"

  template {
    containers {
      image = var.image # e.g. "REGION-docker.pkg.dev/PROJECT/REPO/IMAGE:TAG" —
      # see use-cases/gke-artifact-registry/ for a
      # repository this could pull from

      resources {
        limits = {
          cpu    = var.cpu
          memory = var.memory
        }
      }
    }

    scaling {
      # 0 lets Cloud Run scale to zero when idle — no cost while unused,
      # at the expense of a cold-start on the next request. Set above 0
      # for latency-sensitive services that can't tolerate cold starts.
      min_instance_count = var.min_instances
      max_instance_count = var.max_instances # caps worst-case cost from
      # a traffic spike or a
      # runaway retry loop
    }
  }
}

# Cloud Run services require an explicit IAM grant to be publicly invocable
# — by default, even a deployed service returns 403 to unauthenticated
# callers. This resource is only created when var.allow_unauthenticated is
# true, using `count` as a conditional-resource pattern (0 or 1 instances).
resource "google_cloud_run_v2_service_iam_member" "public" {
  count = var.allow_unauthenticated ? 1 : 0

  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_service.default.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}
