# Use Case: GKE Cluster + Artifact Registry

This is the **canonical, fully-annotated example** for the whole learning hub. Every
tutorial in [`docs/tutorial/`](../../docs/tutorial/), every cheat sheet example, and most
interview-prep answers reference the code in this directory. If you only read one thing
in this repo, read `main.tf` here — every block is commented top to bottom.

## What this deploys

- A **GCS bucket** to hold Terraform's own remote state
- A **GKE cluster** (regional, control plane only)
- A **custom-managed GKE node pool** (autoscaling, preemptible, the GKE default pool is removed)
- An **Artifact Registry** Docker repository for container images
- An **IAM binding** granting a CI/CD service account push access to that repository

This is the smallest realistic slice of "build a container image, push it, run it on
Kubernetes" on GCP. See [`architecture.md`](./architecture.md) for how the pieces connect.

## Prerequisites

1. A GCP project with billing enabled and these APIs enabled:
   `container.googleapis.com`, `artifactregistry.googleapis.com`, `storage.googleapis.com`,
   `iam.googleapis.com`.
2. [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.5 and the
   [`gcloud` CLI](https://cloud.google.com/sdk/docs/install).
3. A service-account key file authorized on that project, saved as `account.json` in
   this directory (see [`docs/tutorial/02-gcp-provider-and-auth.md`](../../docs/tutorial/02-gcp-provider-and-auth.md)
   for this and better alternatives to a long-lived key file).
4. A globally-unique GCS bucket name for state (bucket names are unique across *all* of
   GCS, not just your project).

## How to run

```bash
cd use-cases/gke-artifact-registry

# 1. Provide your real values (this file is gitignored, safe to fill in for real)
cp terraform.tfvars.example terraform.tfvars
# edit terraform.tfvars: set project_id and state_bucket at minimum

# 2. Bootstrap: the backend block points at a bucket that must already exist.
#    First run locally (no backend) to create it, OR create it by hand first:
gcloud storage buckets create gs://your-real-bucket-name --location=us-east1

# 3. Update the two hardcoded literals in main.tf's `backend "gcs"` block
#    (bucket + prefix) to match your real bucket — see the comment there for
#    why this can't just read from a variable.

# 4. Now initialize against the real backend, then plan/apply as usual
terraform init
terraform plan
terraform apply

# When you're done exploring:
terraform destroy
```

Full command-by-command walkthrough: [`docs/tutorial/07-terraform-workflow.md`](../../docs/tutorial/07-terraform-workflow.md).

## Files

| File | Purpose |
| --- | --- |
| `main.tf` | All resources — provider, state bucket, backend, GKE cluster + node pool, Artifact Registry, IAM |
| `variables.tf` | Every input variable, with defaults and rationale |
| `output.tf` | Every output value, with who consumes it and why |
| `terraform.tfvars.example` | Template for your real values — copy to `terraform.tfvars` (gitignored) |
| `architecture.md` | Text diagram of how the resources relate |

## Related docs

- **Interactive Lab**: [`docs/interactive-lab.md`](../../docs/interactive-lab.md) — 18 tasks with hints and solutions covering getting started, containerizing applications, setting up IAM, GKE, GCS, and Cloud Run.
- Tutorials: [`docs/tutorial/`](../../docs/tutorial/) — 7 modules, each walks through part of this code
- Cheat sheets: [`docs/cheatsheets/`](../../docs/cheatsheets/)
- Interview prep: [`docs/interview-prep/`](../../docs/interview-prep/)
- Line-by-line walkthrough: [`examples/this-repo-explained.md`](../../examples/this-repo-explained.md)
- Reusable starter templates for other GCP resources: [`templates/`](../../templates/)
