# =============================================================================
# TEMPLATE: IAM service account with project-level role bindings
# =============================================================================
# What this creates: a dedicated service account plus a project IAM role
# for each role in var.roles. Deliberately does NOT create a downloadable
# key by default — see the note on google_service_account_key below.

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
}

resource "google_service_account" "default" {
  account_id = var.account_id # becomes part of the generated email:
  # ACCOUNT_ID@PROJECT.iam.gserviceaccount.com
  display_name = var.display_name
  project      = var.project_id
}

# Uses _iam_member (additive, one role + one member) rather than
# _iam_binding or _iam_policy — see docs/tutorial/05-artifact-registry.md
# and docs/interview-prep/intermediate-questions.md Q7 for why this
# matters. _member is the right default for a reusable template like this
# one, since it won't clobber roles this same service account might also
# receive from a completely different Terraform config.
resource "google_project_iam_member" "roles" {
  for_each = toset(var.roles)

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.default.email}"
}

# -----------------------------------------------------------------------------
# Deliberately no google_service_account_key resource here.
# -----------------------------------------------------------------------------
# Generating a long-lived downloadable key is almost never the right default
# — see docs/tutorial/02-gcp-provider-and-auth.md and
# docs/interview-prep/advanced-questions.md Q3 for why Workload Identity /
# Workload Identity Federation is preferred. If you genuinely need a key
# (e.g. for a system that can't use either), add:
#
# resource "google_service_account_key" "default" {
#   service_account_id = google_service_account.default.name
# }
#
# ...and treat the resulting private_key output as a secret from the
# moment it's created: it's long-lived, doesn't expire on its own, and
# will also exist in Terraform state (see the sensitive-output caveat in
# docs/interview-prep/advanced-questions.md Q10).
