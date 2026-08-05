# Template: Cloud Run Service

A Cloud Run v2 service with autoscaling bounds and an opt-in public-invocation IAM
binding.

## Use this as a starting point for

Deploying a containerized HTTP service without managing servers or clusters — the
simplest way to run a container that only needs to respond to requests (as opposed to a
long-running background workload, which fits GKE or a Compute Engine VM better).

## Usage

```bash
cd templates/gcp-cloud-run
terraform init
terraform apply \
  -var="project_id=your-real-project" \
  -var="image=us-east1-docker.pkg.dev/your-real-project/your-repo/your-image:latest" \
  -var="allow_unauthenticated=true"
```

## Inputs

| Variable | Default | Description |
| --- | --- | --- |
| `project_id` | `your-gcp-project-id` | GCP project |
| `region` | `us-east1` | Deployment region |
| `service_name` | `sample-service` | Cloud Run service name |
| `image` | Google's public hello-world sample | Container image to deploy |
| `cpu` | `1` | vCPU limit |
| `memory` | `512Mi` | Memory limit |
| `min_instances` | `0` | Scale-to-zero floor |
| `max_instances` | `10` | Cost ceiling |
| `allow_unauthenticated` | `false` | Public invoke access |

## Outputs

`service_url`, `service_name`

## Notes

- `allow_unauthenticated = false` (the default) means every caller needs a valid GCP
  identity token — the right default for internal services; flip to `true` only for
  genuinely public endpoints.
- To pull from this repo's own use case's registry, point `image` at
  `<region>-docker.pkg.dev/<project>/cloud-run-artifact-registry/<image>:<tag>` — see
  [`use-cases/gke-artifact-registry/`](../../use-cases/gke-artifact-registry/).
