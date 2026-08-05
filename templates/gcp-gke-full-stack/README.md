# Template: GKE Full Stack (Production-Shaped)

A dedicated VPC-native network, a private GKE cluster with Workload Identity, and an
autoscaling node pool running Shielded VMs. This goes further than
[`use-cases/gke-artifact-registry/`](../../use-cases/gke-artifact-registry/), which is
written to be the simplest possible teaching example — this template shows what changes
once you're building for production. Read both to see the contrast explicitly:

| | Learning use case | This template |
| --- | --- | --- |
| Network | Project default | Dedicated VPC-native, custom secondary ranges |
| Node public IPs | Yes (not addressed) | No — `enable_private_nodes = true` |
| Workload → GCP API auth | Node OAuth scopes only | Workload Identity |
| Node security | Default | Shielded VMs (secure boot + integrity monitoring) |
| `deletion_protection` | `false` (learning repo, torn down freely) | `true` (protect against accidental destroy) |
| `preemptible` default | `true` (minimize learning cost) | `false` (production stability by default) |

## Usage

```bash
cd templates/gcp-gke-full-stack
terraform init
terraform apply \
  -var="project_id=your-real-project" \
  -var='master_authorized_networks=[{name="my-ip", cidr="YOUR.IP.HERE/32"}]'

gcloud container clusters get-credentials production-gke-cluster \
  --region us-east1 --project your-real-project
```

Without `master_authorized_networks` set, nothing (not even your own machine) can reach
the control-plane endpoint — the cluster still runs, but you can't `kubectl` into it.

## Inputs

See `variables.tf` — the full list includes `project_id`, `region`, `network_name`,
`subnet_name`, `subnet_cidr`, `pods_cidr`, `services_cidr`, `cluster_name`,
`master_ipv4_cidr_block`, `master_authorized_networks`, `machine_type`, `preemptible`,
`min_node_count`, `max_node_count`.

## Outputs

`cluster_name`, `cluster_endpoint` (sensitive), `network_id`, `subnet_id`,
`workload_identity_pool`

## Binding a workload to a GCP service account (Workload Identity)

1. Create a GCP service account (e.g. via `templates/gcp-iam-service-account`) with the
   roles your workload actually needs.
2. Grant it `roles/iam.workloadIdentityUser`, scoped to your Kubernetes service account:

   ```hcl
   resource "google_service_account_iam_member" "workload_identity" {
     service_account_id = google_service_account.default.name
     role                = "roles/iam.workloadIdentityUser"
     member              = "serviceAccount:${var.project_id}.svc.id.goog[my-namespace/my-ksa]"
   }
   ```

3. Annotate the Kubernetes service account `my-ksa` in namespace `my-namespace` with
   `iam.gke.io/gcp-service-account=<gcp-sa-email>` (a Kubernetes-side step, outside
   Terraform).

## Notes

- `deletion_protection = true` means `terraform destroy` will fail until you deliberately
  flip it to `false` and `apply` that first — see
  [`docs/cheatsheets/troubleshooting.md`](../../docs/cheatsheets/troubleshooting.md) #10.
- No Cloud NAT is included, so private nodes have no outbound internet path by default —
  add a `google_compute_router` + `google_compute_router_nat` pair if workloads need to
  reach the public internet (e.g. to pull images from a registry outside GCP).
