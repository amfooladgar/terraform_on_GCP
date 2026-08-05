# Architecture: GKE + Artifact Registry

## Diagram

```text
┌─────────────────────────────────────────────────────────────────────────┐
│                          GCP Project (var.project_id)                   │
│                                                                           │
│  ┌───────────────────────────┐        ┌───────────────────────────────┐ │
│  │  STATE STORAGE             │        │  IAM                          │ │
│  │  google_storage_bucket     │◄──────►│  google_artifact_registry_    │ │
│  │  "state"                   │ stores │  repository_iam_binding       │ │
│  │                            │ tf     │  role: artifactregistry.writer│ │
│  │  - versioned                │ state  │  member: terraform-sa@...     │ │
│  │  - holds terraform.tfstate │(backend│                               │ │
│  │    for THIS config          │"gcs") └───────────────┬───────────────┘ │
│  └───────────────────────────┘                         │ grants push     │
│                                                          │ access to       │
│                                                          ▼                 │
│  ┌────────────────────────────────────┐   ┌───────────────────────────┐ │
│  │  GKE CLUSTER                        │   │  ARTIFACT REGISTRY         │ │
│  │  google_container_cluster "primary" │   │  google_artifact_registry_ │ │
│  │                                      │   │  repository "default"      │ │
│  │  - control plane only               │   │                             │ │
│  │  - remove_default_node_pool = true  │   │  - format: DOCKER           │ │
│  │  - deletion_protection = false      │   │  - repository_id:           │ │
│  │                                      │   │    cloud-run-artifact-      │ │
│  │  ┌────────────────────────────────┐│   │    registry                 │ │
│  │  │  NODE POOL                      ││   └──────────────┬──────────────┘ │
│  │  │  google_container_node_pool     ││                  │                │
│  │  │  "primary_nodes"                ││                  │ pulls images   │
│  │  │                                  ││                  │                │
│  │  │  - preemptible VMs               ││◄─────────────────┘                │
│  │  │  - machine_type: e2-standard-2  ││   cluster nodes pull the images   │
│  │  │  - autoscaling: min 1 / max 3   ││   this repo stores, to run as     │
│  │  │  - oauth: logging + monitoring  ││   Pods                            │
│  │  └────────────────────────────────┘│                                    │
│  └──────────────────────────────────────┘                                  │
└─────────────────────────────────────────────────────────────────────────┘

        ▲
        │ authenticates via
        │ account.json (service-account key)
        │
┌───────┴────────┐
│  Terraform CLI  │   (your machine, or CI/CD)
│  provider "google"
└─────────────────┘
```

## Relationships, in words

1. **Terraform CLI → GCP**: authenticates using the service-account key
   (`account.json`) referenced in the `provider "google"` block. Every
   resource below is created by API calls made with this identity.

2. **Terraform CLI → State bucket**: before touching any real
   infrastructure, Terraform reads/writes its state file
   (`terraform/state` prefix) in the GCS bucket declared by the
   `backend "gcs"` block. This is *metadata about* the other resources,
   not something the running application depends on at runtime.

3. **GKE cluster → Node pool**: the node pool resource references the
   cluster by name (`cluster = google_container_cluster.primary.name`),
   which is how Terraform knows to create the cluster first, then attach
   the pool. At the API level, the node pool's VMs join the cluster as
   Kubernetes worker nodes.

4. **Node pool → Artifact Registry**: not a Terraform-level relationship
   (no resource references the other directly) but a *runtime* one —
   Kubernetes on these nodes will be configured (via Pod image
   references, outside this Terraform config) to pull container images
   from this Artifact Registry repository.

5. **IAM binding → Artifact Registry**: grants a specific service account
   (`terraform-sa@...`, typically your CI/CD identity) permission to
   *push* new images into the repository — the write side of the pull
   relationship in (4).

## Why this shape

- **Cluster and node pool are separate resources** so node pools can be
  replaced/upgraded independently of the cluster's lifecycle.
- **State storage is modeled as a Terraform resource, not a manual
  prerequisite**, so its configuration (versioning, storage class) is
  version-controlled and reviewable like everything else — with the
  bootstrapping caveat noted in `main.tf`'s comment on that resource.
- **IAM is scoped to one role on one repository** (`_iam_binding`, not a
  project-wide `_iam_policy`), so this config can't accidentally revoke
  unrelated permissions elsewhere in the project.
