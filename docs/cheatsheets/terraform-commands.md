# Cheat Sheet: Terraform Commands

Quick reference for the Terraform CLI. Concepts behind these: [`docs/tutorial/07-terraform-workflow.md`](../tutorial/07-terraform-workflow.md).

## Core workflow

```bash
terraform init                      # download providers, connect backend
terraform init -upgrade             # also upgrade providers to latest allowed version
terraform init -reconfigure         # backend config changed; don't try to migrate state
terraform init -migrate-state       # backend config changed; migrate existing state to it

terraform fmt                       # rewrite files to canonical formatting
terraform fmt -check                # exit non-zero if formatting would change; don't rewrite
terraform fmt -recursive            # include subdirectories

terraform validate                  # check syntax/internal consistency, no API calls

terraform plan                      # show what would change
terraform plan -out=tfplan          # save the plan to a file for later apply
terraform plan -destroy             # preview what `destroy` would do, without doing it
terraform plan -target=RESOURCE     # limit to one resource + its dependencies (debugging only)
terraform plan -var="region=us-west1"
terraform plan -var-file="prod.tfvars"

terraform apply                     # plan + prompt to confirm + execute
terraform apply tfplan              # apply a previously saved plan file exactly (no re-diff)
terraform apply -auto-approve       # skip the confirmation prompt (CI use only)

terraform destroy                   # plan + prompt to confirm + tear everything down
terraform destroy -target=RESOURCE  # destroy one resource only (rarely what you want)
```

## Inspecting state and outputs

```bash
terraform show                      # human-readable dump of current state
terraform show -json                # machine-readable, for tooling/scripts

terraform output                    # show all outputs
terraform output cluster_name       # show one output
terraform output -raw cluster_name  # unquoted, for shell scripting
terraform output -json              # all outputs as JSON

terraform state list                                   # every resource address in state
terraform state show google_container_cluster.primary  # full attributes of one resource
```

See [`state-management.md`](./state-management.md) for the full `terraform state` subcommand
reference (`mv`, `rm`, `pull`, `push`, `import`, `-replace`).

## Providers and dependency graph

```bash
terraform providers                 # show required providers and their sources
terraform providers lock            # write/update .terraform.lock.hcl for all platforms
terraform version                   # Terraform + provider versions in use

terraform graph                     # dependency graph in DOT format
terraform graph | dot -Tpng > graph.png   # render it (requires Graphviz)
```

## Workspaces

Separate state files for the same config (e.g. dev/staging/prod) without duplicating
code. Not used by this repo's use case (it targets one environment), but common in larger
setups.

```bash
terraform workspace list
terraform workspace new staging
terraform workspace select staging
terraform workspace show
```

## Debugging and recovery

```bash
terraform console                   # interactive REPL to test expressions:
                                     #   > var.project_id
                                     #   > "${var.region}-suffix"

TF_LOG=DEBUG terraform plan         # verbose provider/core logging to stderr
TF_LOG=DEBUG TF_LOG_PATH=./tf.log terraform plan   # ...to a file instead

terraform force-unlock LOCK_ID      # manually clear a stuck state lock —
                                     # only after confirming no other apply
                                     # is actually running
```

## Handy flags across commands

| Flag | Effect |
| --- | --- |
| `-var="key=value"` | Set one variable, highest precedence besides `TF_VAR_*` |
| `-var-file=path.tfvars` | Load variables from a file |
| `-target=ADDRESS` | Limit the operation to one resource + dependencies (debugging escape hatch, not a normal workflow tool) |
| `-lock=false` | Skip state locking (dangerous with concurrent runs) |
| `-input=false` | Fail instead of interactively prompting for missing variables (CI use) |
| `-no-color` | Plain output, useful for piping into other tools |

## Example: this repo's use case, end to end

```bash
cd use-cases/gke-artifact-registry
terraform init
terraform fmt -check
terraform validate
terraform plan
terraform apply
terraform output
terraform destroy
```
