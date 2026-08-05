# 05 — Artifact Registry & Container Management

**What you'll learn:** what Artifact Registry is and how it relates to the older
Container Registry, how this use case's repository is configured, and the three
different ways Terraform can manage IAM on a GCP resource — including which one this
config uses and why the other two are riskier to mix in.

## What Artifact Registry is

Artifact Registry is Google's current-generation package and container image registry —
the successor to the older, now-deprecated Container Registry (`gcr.io`). One Artifact
Registry *repository* holds packages of a single format (Docker images, Maven artifacts,
npm packages, Python wheels, APT/YUM packages, or generic files) and integrates with GCP
IAM for access control, unlike some third-party registries that need their own
auth system.

## The repository resource

From [`use-cases/gke-artifact-registry/main.tf`](../../use-cases/gke-artifact-registry/main.tf):

```hcl
resource "google_artifact_registry_repository" "default" {
  project       = var.project_id
  location      = var.region
  repository_id = "cloud-run-artifact-registry"
  format        = "DOCKER"
  description   = "container image repository for this use case"
}
```

- **`repository_id`** — becomes part of the image push/pull path:
  `REGION-docker.pkg.dev/PROJECT/REPO_ID/IMAGE`. This one is named for its original
  Cloud Run–focused use case, but nothing about the repository itself is Cloud
  Run-specific — the same repository can just as well serve images to the GKE cluster
  defined alongside it in this config.
- **`format = "DOCKER"`** — Artifact Registry supports several formats
  (`DOCKER`, `MAVEN`, `NPM`, `PYPI`, `APT`, `YUM`, and a generic format) in the same
  service. `DOCKER` is what's needed to store the container images this use case's GKE
  cluster (or a Cloud Run service) would pull at deploy time.

## The IAM binding resource

```hcl
resource "google_artifact_registry_repository_iam_binding" "default" {
  repository = google_artifact_registry_repository.default.name
  location   = var.region
  role       = "roles/artifactregistry.writer"
  project    = var.project_id

  members = [
    "serviceAccount:terraform-sa@your-gcp-project-id.iam.gserviceaccount.com"
  ]
}
```

- **`role = "roles/artifactregistry.writer"`** — allows pushing (and pulling) images
  to/from this specific repository. It does **not** grant admin rights over the
  repository (can't delete it or change its IAM policy) — the minimum a CI pipeline
  needs to publish images, and nothing more.

## Three ways to manage GCP IAM in Terraform — and why they don't mix

This is one of the most commonly misunderstood corners of Terraform-on-GCP, and worth
internalizing early:

| Resource suffix | Scope | Behavior |
| --- | --- | --- |
| `_iam_binding` (used here) | One role | **Authoritative** for that one role — Terraform overwrites the member list for `roles/artifactregistry.writer` to exactly match what's declared, removing any member added outside this Terraform config |
| `_iam_member` | One role + one member | **Additive** — only ever adds/removes its own single member, safe to combine with bindings managed elsewhere (by hand, or by a different Terraform config) |
| `_iam_policy` | Every role on the resource | **Authoritative for everything at once** — applying it removes any role/member not explicitly listed in the policy, including ones you never meant to touch |

Why this use case picks `_iam_binding`: it's predictable and drift-free for the one role
it manages (`artifactregistry.writer`), without the blast radius of `_iam_policy`, which
could silently strip unrelated grants (e.g. someone else's `artifactregistry.reader`
binding) the next time this config runs. `_iam_member` would also be safe here, but
`_iam_binding` better expresses intent when this config is meant to be the sole owner of
who has write access.

**The rule to remember**: never manage the same role on the same resource with both
`_iam_binding` and `_iam_member` in the same or different configs — whichever applies
last will fight the other for control of that role's member list, causing perpetual
drift between plans.

## Check your understanding

1. If you `terraform apply` this config, then a teammate manually grants a second service
   account `roles/artifactregistry.writer` in the Cloud Console, what happens the next
   time this config runs `terraform apply`?
2. Why would using `google_artifact_registry_repository_iam_policy` instead of
   `_iam_binding` here be riskier, even though it would "work" for granting this one role?
3. What's the real difference between `repository_id` in `google_artifact_registry_repository`
   and the resource's Terraform name (`"default"`)?

See [`docs/interview-prep/advanced-questions.md`](../interview-prep/advanced-questions.md)
and [`docs/interview-prep/scenario-questions.md`](../interview-prep/scenario-questions.md).

**Previous:** [04 — GKE Cluster & Managed Node Pools](./04-gke-cluster-and-node-pools.md)
**Next:** [06 — Variables, Outputs, Locals, and Data Types](./06-variables-outputs-locals-types.md)
