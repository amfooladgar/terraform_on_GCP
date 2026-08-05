# Cheat Sheet: Common `google_*` Resources

Required vs. optional arguments for the GCP resources you'll meet most often. Not
exhaustive — see the [Terraform Google provider docs](https://registry.terraform.io/providers/hashicorp/google/latest/docs)
for the full argument list of any resource. This use case's resources are marked ★; see
[`use-cases/gke-artifact-registry/main.tf`](../../use-cases/gke-artifact-registry/main.tf)
for fully-commented, real usage.

## ★ `google_storage_bucket`

| Argument | Required? | Notes |
| --- | --- | --- |
| `name` | required | globally unique across all of GCS |
| `location` | required | region or multi-region |
| `project` | optional | defaults to provider's `project` |
| `storage_class` | optional | `STANDARD`, `NEARLINE`, `COLDLINE`, `ARCHIVE` |
| `force_destroy` | optional | allow destroy while non-empty; default `false` |
| `versioning` | optional | nested block, `enabled = true/false` |
| `uniform_bucket_level_access` | optional | recommended `true` — IAM-only access, no legacy ACLs |

## ★ `google_container_cluster`

| Argument | Required? | Notes |
| --- | --- | --- |
| `name` | required | |
| `location` | required | a region → regional (HA) cluster; a zone → zonal cluster |
| `remove_default_node_pool` | optional | pair with a separate `google_container_node_pool` |
| `initial_node_count` | required if removing default pool | sizes the (soon-removed) default pool |
| `deletion_protection` | optional | defaults `true` as of recent provider versions — this repo sets `false` deliberately |
| `network` / `subnetwork` | optional | defaults to the project's default VPC if omitted |
| `release_channel` | optional | `RAPID`, `REGULAR`, `STABLE` — governs auto Kubernetes version selection |

## ★ `google_container_node_pool`

| Argument | Required? | Notes |
| --- | --- | --- |
| `name` | required | |
| `cluster` | required | references the parent cluster |
| `location` | required | must match the cluster's location |
| `node_count` | required unless `autoscaling` set | initial size |
| `node_config` | optional block | `machine_type`, `preemptible`/`spot`, `oauth_scopes`, `disk_size_gb`, `labels`, `taint` |
| `autoscaling` | optional block | `min_node_count`, `max_node_count` |
| `management` | optional block | `auto_repair`, `auto_upgrade` |

## ★ `google_artifact_registry_repository`

| Argument | Required? | Notes |
| --- | --- | --- |
| `repository_id` | required | part of the image path |
| `format` | required | `DOCKER`, `MAVEN`, `NPM`, `PYPI`, `APT`, `YUM`, `GENERIC` |
| `location` | required | |
| `project` | optional | defaults to provider's `project` |
| `description` | optional | |
| `cleanup_policies` | optional block | auto-delete old image versions by age/count |

## ★ `google_artifact_registry_repository_iam_binding` / `_member` / `_policy`

| Argument | Required? | Notes |
| --- | --- | --- |
| `repository` | required | |
| `location` | required | |
| `role` | required | e.g. `roles/artifactregistry.writer`, `.reader` |
| `members` (`_binding`) / `member` (`_member`) | required | `"serviceAccount:...`, `"user:...`, `"group:..."` prefix required |

See [`docs/tutorial/05-artifact-registry.md`](../tutorial/05-artifact-registry.md) for
why `_binding` vs `_member` vs `_policy` matters.

## `google_compute_network` (VPC)

| Argument | Required? | Notes |
| --- | --- | --- |
| `name` | required | |
| `auto_create_subnetworks` | optional | `false` recommended — define subnets explicitly instead |
| `routing_mode` | optional | `REGIONAL` (default) or `GLOBAL` |

## `google_compute_subnetwork`

| Argument | Required? | Notes |
| --- | --- | --- |
| `name` | required | |
| `ip_cidr_range` | required | e.g. `10.0.0.0/24` |
| `region` | required | |
| `network` | required | reference to a `google_compute_network` |
| `private_ip_google_access` | optional | lets VMs without external IPs reach Google APIs |

## `google_cloud_run_v2_service`

| Argument | Required? | Notes |
| --- | --- | --- |
| `name` | required | |
| `location` | required | |
| `template` | required block | contains `containers`, each with `image`, `resources`, `env` |
| `ingress` | optional | `INGRESS_TRAFFIC_ALL`, `INGRESS_TRAFFIC_INTERNAL_ONLY`, etc. |

## `google_sql_database_instance`

| Argument | Required? | Notes |
| --- | --- | --- |
| `name` | required | |
| `database_version` | required | e.g. `POSTGRES_15`, `MYSQL_8_0` |
| `region` | required | |
| `settings` | required block | `tier` (machine size), `disk_size`, `backup_configuration`, `ip_configuration` |
| `deletion_protection` | optional | strongly recommended `true` for anything with real data |

## `google_service_account`

| Argument | Required? | Notes |
| --- | --- | --- |
| `account_id` | required | becomes part of the generated email |
| `display_name` | optional | |
| `project` | optional | defaults to provider's `project` |

## `google_project_iam_member`

| Argument | Required? | Notes |
| --- | --- | --- |
| `project` | required | |
| `role` | required | project-level role |
| `member` | required | `"serviceAccount:...`, etc. |

Same `_binding`/`_member`/`_policy` split as Artifact Registry IAM applies at the project
level too — same caution about not mixing them for the same role.

## `google_cloudfunctions2_function`

| Argument | Required? | Notes |
| --- | --- | --- |
| `name` | required | |
| `location` | required | |
| `build_config` | required block | `runtime`, `entry_point`, `source` (points at a GCS object with the zipped code) |
| `service_config` | required block | `available_memory`, `timeout_seconds`, `environment_variables` |

## Where to see these in a complete, working config

Each has a self-contained starter in [`templates/`](../../templates/):
`gcp-vpc-network`, `gcp-cloud-run`, `gcp-cloud-sql`, `gcp-iam-service-account`,
`gcp-cloud-functions`, `gcp-gke-full-stack`.
