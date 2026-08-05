# Cheat Sheet: Troubleshooting — Top 20 Errors

Real errors you'll hit working with Terraform on GCP, grouped by phase.

## Auth & credentials

### 1. `Error: google: could not find default credentials`

**Cause:** no `credentials` in the provider block, no `GOOGLE_APPLICATION_CREDENTIALS`
env var, and no ADC cached locally.
**Fix:** either set `credentials = "account.json"` (with a real file present), or run
`gcloud auth application-default login`. See [`docs/tutorial/02-gcp-provider-and-auth.md`](../tutorial/02-gcp-provider-and-auth.md).

### 2. `Error: JSON credentials are not valid`

**Cause:** the `credentials` value isn't a real file path *and* isn't valid inline JSON
— usually a placeholder string (like this repo's genericized `"account.json"` before you
provide a real file) or a typo'd path.
**Fix:** confirm the file exists at that path and is a real, complete service-account key
JSON file.

### 3. `Error 403: ... does not have permission to access ... (or it may not exist)`

**Cause:** the authenticated identity lacks an IAM role for that action — GCP
deliberately returns the same error whether the resource doesn't exist or you just can't
see it, to avoid leaking existence information.
**Fix:** grant the missing role (check the specific API's required roles in GCP docs);
confirm you're authenticated as the identity you think you are with `gcloud auth list`.

### 4. `Error 403: ... API has not been used in project ... before or it is disabled`

**Cause:** the GCP API for that resource type isn't enabled on the project.
**Fix:** `gcloud services enable SERVICE_NAME.googleapis.com` (e.g.
`container.googleapis.com`, `artifactregistry.googleapis.com`).

## Backend & state

### 5. `Error: Backend configuration changed`

**Cause:** you edited the `backend "gcs" { }` block (bucket, prefix, etc.) since the last
`init`.
**Fix:** `terraform init -reconfigure` (discard old backend, use new) or
`terraform init -migrate-state` (move existing state to the new backend config).

### 6. `Error: Failed to get existing workspaces: querying Cloud Storage failed`

**Cause:** the state bucket named in `backend "gcs"` doesn't exist yet, or credentials
can't reach it — the bootstrapping problem.
**Fix:** create the bucket first (manually or via a local-state-only first apply); see
[`docs/tutorial/03-remote-state-gcs-backend.md`](../tutorial/03-remote-state-gcs-backend.md).

### 7. `Error: Error acquiring the state lock`

**Cause:** another `plan`/`apply` is genuinely running concurrently, or a previous run
crashed and left a stale lock.
**Fix:** wait if a run is genuinely active; otherwise confirm nothing's running and use
`terraform force-unlock LOCK_ID`.

### 8. Resource shows as "will be created" but it already exists in GCP

**Cause:** it was created outside Terraform (by hand, by another tool) and was never
imported into this config's state.
**Fix:** `terraform import` it (see [`state-management.md`](./state-management.md)), or
rename it in GCP first if you genuinely want Terraform to create a separate one.

## Plan/apply surprises

### 9. Plan shows changes even though nobody edited the `.tf` files

**Cause:** drift — someone or something changed the real resource outside Terraform.
**Fix:** `terraform plan -refresh-only` to see exactly what drifted, then either accept it
(`apply -refresh-only`) or `apply` normally to push your config back over the drift.

### 10. `Error: Instance cannot be destroyed` / deletion protection

**Cause:** `deletion_protection = true` (default on many GCP resources in recent provider
versions) is blocking a `destroy` or a replace.
**Fix:** deliberately set `deletion_protection = false`, `apply` that change, then
destroy/replace. This use case sets it `false` from the start for exactly this reason —
see the comment on `google_container_cluster.primary` in
[`use-cases/gke-artifact-registry/main.tf`](../../use-cases/gke-artifact-registry/main.tf).

### 11. `Error 409: resource already exists`

**Cause:** something with that exact name already exists in GCP (often from a previous
partial apply that failed after creating the resource but before recording it fully in
state, or a globally-unique name collision like a GCS bucket).
**Fix:** either `import` the existing one, delete it if it's junk, or rename yours (common
for bucket names, which are globally unique across all of GCS, not just your project).

### 12. Unexpected destroy-and-recreate (`-/+`) on a small change

**Cause:** the argument you changed is one of that resource's "ForceNew" attributes —
some fields (often `location`, `region`, `name` on certain resource types) can't be
updated in place at the API level.
**Fix:** check the provider docs for that resource — fields marked "Changing this forces
a new resource" will always behave this way; plan around it (e.g. add-then-remove instead
of edit-in-place for anything stateful).

### 13. `Error: Cycle: ...`

**Cause:** two or more resources reference each other, directly or through a chain,
creating a dependency loop Terraform can't order.
**Fix:** break the cycle — usually one of the references shouldn't exist, or needs an
intermediate resource (e.g. a placeholder) to sequence creation correctly.

## GKE-specific

### 14. `Error 400: Node pool requires recreation ... machine_type change`

**Cause:** `machine_type` (like several `node_config` fields) can't be changed in place on
an existing node pool.
**Fix:** expect and accept the replace, or add a new pool alongside the old one and
migrate workloads before removing it (see the comment on `remove_default_node_pool` in
main.tf for why separating cluster/pool resources enables exactly this pattern).

### 15. `kubectl` can't connect after `terraform apply` succeeds

**Cause:** Terraform provisioned the cluster but this use case's outputs don't expose
kubeconfig-relevant values (see [`docs/tutorial/06-variables-outputs-locals-types.md`](../tutorial/06-variables-outputs-locals-types.md)) — you still need a separate step.
**Fix:** `gcloud container clusters get-credentials CLUSTER_NAME --region REGION`.

### 16. Node pool stuck "reconciling" / nodes not joining

**Cause:** often an IAM/OAuth scope issue (nodes can't reach required GCP APIs) or a
quota limit (regional CPU/IP quota exhausted).
**Fix:** check `gcloud container operations list`; check project quotas in Cloud Console;
confirm `oauth_scopes` includes at minimum logging/monitoring.

## Config-level

### 17. `Error: Unsupported argument`

**Cause:** typo'd argument name, or using an argument from a newer/older provider version
than what's pinned.
**Fix:** check `.terraform.lock.hcl` for the pinned provider version and cross-reference
that specific version's docs; run `terraform init -upgrade` if you need a newer one.

### 18. `Error: Invalid count argument` / `for_each` with unknown value

**Cause:** `count` or `for_each` was given a value only known after apply (e.g. derived
from another resource's computed attribute) — Terraform needs these values at plan time.
**Fix:** restructure so the count/for_each source is knowable from config/variables
alone, not from another resource's runtime output.

### 19. `terraform fmt -check` fails in CI but not locally

**Cause:** someone committed unformatted `.tf` (or hand-edited after `fmt` ran).
**Fix:** run `terraform fmt -recursive` and commit the result; add a pre-commit hook or
CI gate so it can't recur.

### 20. Provider version constraint errors on `terraform init`

**Cause:** `.terraform.lock.hcl` pins a version that's since been yanked, or your
`required_providers` block constraint no longer matches anything available.
**Fix:** loosen or update the version constraint, then `terraform init -upgrade` to
regenerate the lock file.

## Where to look next

- Command reference: [`terraform-commands.md`](./terraform-commands.md)
- State operations: [`state-management.md`](./state-management.md)
- `TF_LOG=DEBUG terraform plan` for verbose diagnostics on anything not covered here
