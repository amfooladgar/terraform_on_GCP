# Cheat Sheet: State Management

Concepts: [`docs/tutorial/03-remote-state-gcs-backend.md`](../tutorial/03-remote-state-gcs-backend.md).

## `terraform state list` / `show`

```bash
terraform state list                                    # every resource address in state
terraform state list google_container_node_pool.*       # filter by pattern

terraform state show google_container_cluster.primary   # full current attributes of one resource
```

## `terraform state mv` — rename without destroy/recreate

Use when you rename a resource in code, or move it into/out of a module — updates state
to match the new address without touching the real infrastructure.

```bash
# Renamed the resource label in main.tf from "primary" to "gke":
terraform state mv google_container_cluster.primary google_container_cluster.gke

# Moved into a module:
terraform state mv google_container_cluster.primary module.gke.google_container_cluster.primary
```

Run `terraform plan` right after — it should show **no changes** if the move was done
correctly. Any diff means the address doesn't fully match the resource's new declaration.

## `terraform state rm` — stop managing, without destroying

Removes a resource from state **only** — the real GCP resource is untouched, but
Terraform forgets about it entirely (next `plan` will offer to create it again if it's
still in your `.tf` files, since Terraform now believes it doesn't exist).

```bash
terraform state rm google_storage_bucket.state
```

Use when: you're deliberately handing a resource off to be managed by hand, by a
different Terraform config, or by another tool.

## `terraform import` — start managing something that already exists

Brings a manually-created (or otherwise unmanaged) real resource under Terraform's
control by writing it into state, matched against a resource block you've already
written in `.tf` (import does **not** generate the `.tf` code for you in older Terraform
versions — you write the resource block first, matching the real resource's config, then
import).

```bash
# 1. Write the resource block in .tf matching the real resource's config
# 2. Then:
terraform import google_artifact_registry_repository.default \
  projects/your-project/locations/us-east1/repositories/cloud-run-artifact-registry

# 3. terraform plan should show no changes if the .tf block matches reality exactly
```

Newer Terraform versions also support a declarative `import` block in `.tf` files as an
alternative to the `terraform import` CLI command.

## `-replace` (modern taint/untaint)

Forces a specific resource to be destroyed and recreated on the next apply, even though
nothing in its config changed — useful when a resource is in a broken state that only a
fresh create fixes.

```bash
terraform apply -replace="google_container_node_pool.primary_nodes"
```

`terraform taint` / `terraform untaint` do the same thing but are the older, deprecated
CLI form — prefer `-replace` in current Terraform versions.

## `terraform refresh` (via `plan -refresh-only`)

Reconciles state with real infrastructure without changing either your config or real
resources — useful to see (and optionally accept) drift caused by manual changes outside
Terraform.

```bash
terraform plan -refresh-only     # show what's drifted, without applying anything
terraform apply -refresh-only    # accept the drift into state (doesn't touch real infra)
```

(Standalone `terraform refresh` still exists but is deprecated in favor of
`plan`/`apply -refresh-only`, which show you the diff before committing to it.)

## `terraform state pull` / `push` — raw state file access

Escape hatches for direct state file manipulation — reach for `mv`/`rm`/`import` above
first; only drop to raw JSON editing when nothing else fits.

```bash
terraform state pull > state.json    # download current state as JSON
# ... hand-edit state.json very carefully ...
terraform state push state.json      # upload the modified state back
```

**Always back up state before `push`** — a malformed push can corrupt Terraform's only
record of your real infrastructure. This repo's state bucket has `versioning { enabled =
true }` specifically so a bad push is recoverable — see the comment on that resource in
[`use-cases/gke-artifact-registry/main.tf`](../../use-cases/gke-artifact-registry/main.tf).

## Locking

GCS backends lock automatically during `plan`/`apply` — a second concurrent run will wait
or fail with a lock error rather than corrupt state. If a run crashes mid-operation and
leaves a stale lock:

```bash
terraform force-unlock LOCK_ID   # only after confirming no other apply is actually running
```
