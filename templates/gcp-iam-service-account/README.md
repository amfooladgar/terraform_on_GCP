# Template: IAM Service Account

A dedicated service account with a configurable list of project-level IAM role grants.
No downloadable key is created by default — see the note in `main.tf`.

## Use this as a starting point for

Any workload that needs its own least-privilege identity — a CI/CD pipeline, a Cloud Run
service, a GKE workload via Workload Identity — instead of running as the project's
default compute service account (which typically has far broader access than any one
workload needs).

## Usage

```bash
cd templates/gcp-iam-service-account
terraform init
terraform apply \
  -var="project_id=your-real-project" \
  -var="account_id=my-app-sa" \
  -var='roles=["roles/artifactregistry.reader", "roles/logging.logWriter"]'
```

## Inputs

| Variable | Default | Description |
| --- | --- | --- |
| `project_id` | `your-gcp-project-id` | GCP project |
| `account_id` | `sample-sa` | Service account ID (becomes part of its email) |
| `display_name` | `Sample Service Account` | Human-readable name |
| `roles` | `["roles/logging.logWriter", "roles/monitoring.metricWriter"]` | Project-level roles to grant |

## Outputs

`email`, `id`, `name` — feed `email` into other resources' IAM `member` arguments (e.g.
`"serviceAccount:${output.email}"`), or into a Workload Identity binding.

## Notes

- Uses `google_project_iam_member` (additive, one role + one member) rather than
  `_iam_binding`/`_iam_policy` — see
  [`docs/interview-prep/intermediate-questions.md`](../../docs/interview-prep/intermediate-questions.md)
  Q7 for why that matters for a reusable template specifically.
- No `google_service_account_key` resource — see the comment block at the bottom of
  `main.tf` for why, and how to add one if you genuinely need it.
- To bind this service account to a Kubernetes service account via Workload Identity
  (letting pods on `templates/gcp-gke-full-stack` authenticate as this identity), add a
  `google_service_account_iam_member` granting `roles/iam.workloadIdentityUser` to
  `"serviceAccount:PROJECT.svc.id.goog[NAMESPACE/KSA_NAME]"`.
