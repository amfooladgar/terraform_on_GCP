# Template: Cloud Function (2nd gen)

A 2nd-generation Cloud Function deployed from local source in `src/`, with the zip
build/upload automated via the `archive` and `google` providers — no manual `gcloud`
packaging step needed.

## Use this as a starting point for

Small, event- or HTTP-triggered pieces of logic that don't need a full container image
or a persistent service — webhook handlers, scheduled jobs, lightweight APIs.

## Usage

```bash
cd templates/gcp-cloud-functions
terraform init
terraform apply \
  -var="project_id=your-real-project" \
  -var="source_bucket_name=your-real-project-functions-source"

curl "$(terraform output -raw function_uri)?name=Terraform"
```

The included `src/main.py` is a minimal working `functions_framework` HTTP handler —
deploy it as-is first to confirm the template works end to end, then replace it with
your own code (update `entry_point` in `variables.tf` if you rename the function).

## Inputs

| Variable | Default | Description |
| --- | --- | --- |
| `project_id` | `your-gcp-project-id` | GCP project |
| `region` | `us-east1` | Deployment region |
| `function_name` | `sample-function` | Function name |
| `source_bucket_name` | `your-gcp-project-id-functions-source` | GCS bucket for zipped source (globally unique) |
| `source_dir` | `./src` | Local directory to zip and deploy |
| `runtime` | `python312` | |
| `entry_point` | `hello` | Must match the function defined in `source_dir` |
| `memory` | `256M` | |
| `timeout_seconds` | `60` | |
| `max_instances` | `10` | Cost ceiling |
| `environment_variables` | `{}` | |
| `allow_unauthenticated` | `false` | Public invoke access |

## Outputs

`function_uri`, `function_name`

## Notes

- Source is re-zipped on every `plan`/`apply`; the uploaded object name includes an MD5
  hash of the zip contents, so a code change automatically triggers a redeploy — no
  manual cache-busting needed.
- Cloud Functions (2nd gen) run on Cloud Run under the hood, so the public-invocation IAM
  pattern is identical to `templates/gcp-cloud-run`.
