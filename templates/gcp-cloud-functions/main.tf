# =============================================================================
# TEMPLATE: Cloud Function (2nd gen) deployed from local source
# =============================================================================
# What this creates: a GCS bucket to hold the function's zipped source code,
# the zipped source itself (built automatically from ./src via the archive
# provider), and the function deployment, with optional public invocation.

terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

resource "google_storage_bucket" "source" {
  name                        = var.source_bucket_name # must be globally unique
  location                    = var.region
  project                     = var.project_id
  uniform_bucket_level_access = true # IAM-only access, no legacy per-object ACLs
  force_destroy               = true # safe to destroy freely; holds only build artifacts, not user data
}

# Zips ./src at plan time — the output_md5 in the zip's filename means a
# code change automatically produces a new object name, which in turn
# forces the function to redeploy with the new source (rather than silently
# keeping stale code because the object name never changed).
data "archive_file" "source" {
  type        = "zip"
  source_dir  = var.source_dir
  output_path = "${path.module}/.build/function-source.zip"
}

resource "google_storage_bucket_object" "source" {
  name   = "source-${data.archive_file.source.output_md5}.zip"
  bucket = google_storage_bucket.source.name
  source = data.archive_file.source.output_path
}

resource "google_cloudfunctions2_function" "default" {
  name     = var.function_name
  location = var.region
  project  = var.project_id

  build_config {
    runtime     = var.runtime
    entry_point = var.entry_point
    source {
      storage_source {
        bucket = google_storage_bucket.source.name
        object = google_storage_bucket_object.source.name
      }
    }
  }

  service_config {
    available_memory      = var.memory
    timeout_seconds       = var.timeout_seconds
    max_instance_count    = var.max_instances
    environment_variables = var.environment_variables
  }
}

# Cloud Functions (2nd gen) are Cloud Run services under the hood and
# require the same explicit IAM grant to be publicly invocable — see the
# same pattern in templates/gcp-cloud-run/main.tf.
resource "google_cloud_run_v2_service_iam_member" "public" {
  count = var.allow_unauthenticated ? 1 : 0

  project  = var.project_id
  location = var.region
  name     = google_cloudfunctions2_function.default.name
  role     = "roles/run.invoker"
  member   = "allUsers"
}
