# 07 — The Full Terraform Workflow

**What you'll learn:** the standard `init → plan → apply → destroy` cycle, what each
command actually does under the hood, and how to run this full cycle against the use
case end to end, safely.

## The core commands

### `terraform init`

Reads the `terraform { backend "gcs" { ... } }` block and connects to that remote state;
downloads and pins the `hashicorp/google` provider plugin (recording the exact version in
`.terraform.lock.hcl`, which should be committed so everyone/CI gets the same provider
version). Safe to re-run any time — required again whenever the backend or required
providers change.

```bash
cd use-cases/gke-artifact-registry
terraform init
```

### `terraform fmt`

Rewrites `.tf` files to Terraform's canonical formatting (alignment, indentation). Every
file in this repo's `use-cases/` and `templates/` directories is `fmt`-clean — run
`terraform fmt -check` in CI to enforce it without auto-modifying files.

```bash
terraform fmt          # rewrites in place
terraform fmt -check   # exits non-zero if anything would change, doesn't modify
```

### `terraform validate`

Checks the configuration is internally consistent — correct syntax, valid resource
argument names, type-correct references — **without** contacting GCP or requiring
credentials to reflect real infrastructure state (though the provider block's
`credentials` value must still parse as either a valid file path or valid JSON, which is
why this repo's placeholder `account.json` value works fine for `validate` even without a
real key file present).

```bash
terraform validate
```

### `terraform plan`

Compares the config against current state (which itself may first refresh against real
GCP resources) and shows exactly what would change: resources to create (`+`), update
in-place (`~`), destroy (`-`), or replace (`-/+`, a destroy followed by a create — happens
when you change an argument that can't be updated in place, like most `location` fields).
**Read every plan before applying it** — this is Terraform's main safety net.

```bash
terraform plan
```

### `terraform apply`

Re-runs the same comparison as `plan`, shows you the diff, and — after you type `yes` —
executes it against real GCP resources.

```bash
terraform apply
# review the plan, then type: yes
```

### `terraform destroy`

The inverse: computes what it would take to remove everything this config manages, shows
you the plan, and (after confirmation) tears it all down.

```bash
terraform destroy
```

## Running the full cycle against this use case

Assuming you've already completed the one-time setup in
[`use-cases/gke-artifact-registry/README.md`](../../use-cases/gke-artifact-registry/README.md)
(real `terraform.tfvars`, real backend bucket, real `account.json`):

```bash
cd use-cases/gke-artifact-registry

terraform fmt -check      # confirm formatting is clean
terraform init             # connect to the GCS backend, download the provider
terraform validate         # confirm the config is internally consistent
terraform plan              # review exactly what will be created — should show
                             # 4 resources to add: state bucket, cluster, node
                             # pool, artifact registry repo, IAM binding (5,
                             # actually — the state bucket plus the four
                             # "real" resources)
terraform apply             # type `yes` after reviewing — this takes several
                             # minutes; GKE cluster creation is the slow part

terraform output            # see project_id, state_bucket, cluster_name,
                             # k8s_version, region

# ... explore, connect kubectl, push an image, etc ...

terraform destroy           # type `yes` to tear everything down when done
```

## What can go wrong, and where to look

- **`Error: Backend configuration changed`** after editing the `backend` block — run
  `terraform init -reconfigure` (or `-migrate-state` if you want to move existing state
  to the new config).
- **`Error 403: ... does not have permission`** — the service account behind
  `account.json` is missing an IAM role; see
  [`docs/cheatsheets/troubleshooting.md`](../cheatsheets/troubleshooting.md).
- **Plan shows unexpected changes on a re-run with nothing edited** — usually drift: someone
  or something changed the real resource outside Terraform (e.g. by hand in the Console).
  `terraform plan` is telling you the truth has diverged from state.

Full command reference: [`docs/cheatsheets/terraform-commands.md`](../cheatsheets/terraform-commands.md).

## Check your understanding

1. What's the practical difference between `terraform validate` and `terraform plan` —
   why can the first succeed while the second fails?
2. You changed the GKE cluster's `location` from a region to a zone. Would `terraform
   plan` show that as an in-place update (`~`) or a replace (`-/+`), and why?
3. After `terraform apply` succeeds, a teammate manually deletes the Artifact Registry
   repository from the Cloud Console. What does the next `terraform plan` show, and why?

See [`docs/interview-prep/scenario-questions.md`](../interview-prep/scenario-questions.md)
for questions in exactly this "what happens when..." shape.

**Previous:** [06 — Variables, Outputs, Locals, and Data Types](./06-variables-outputs-locals-types.md)

---

That's all 7 tutorial modules. Next: [`docs/cheatsheets/`](../cheatsheets/) for quick
reference while you work, or [`docs/interview-prep/`](../interview-prep/) to test
yourself.
