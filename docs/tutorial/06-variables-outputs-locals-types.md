# 06 — Variables, Outputs, Locals, and Data Types

**What you'll learn:** how to declare and use input variables and outputs, the HCL type
system, and what `locals` are for — including how you'd add one to this use case, since
the repo doesn't currently use any.

## Variables: parameterizing a config

A `variable` block declares an input this config accepts. From
[`use-cases/gke-artifact-registry/variables.tf`](../../use-cases/gke-artifact-registry/variables.tf):

```hcl
variable "project_id" {
  type    = string
  default = "your-gcp-project-id"
}

variable "min_node_count" {
  type    = number
  default = 1
}

variable "preemptible" {
  type    = bool
  default = true
}
```

- **`type`** — constrains what values are acceptable; Terraform errors at plan time if you
  pass the wrong shape, before touching any real infrastructure.
- **`default`** — used when nothing overrides the variable. This use case's defaults are
  intentionally safe, generic placeholders (see the file header) — real values are meant
  to come from a gitignored `terraform.tfvars` instead of being hardcoded here.

### Overriding variables

In order of precedence (later wins over earlier):

1. `default` in the `variable` block
2. A `terraform.tfvars` (or `*.auto.tfvars`) file in the working directory
3. `-var-file=other.tfvars` on the command line
4. `-var="key=value"` on the command line
5. `TF_VAR_key` environment variables

This use case ships [`terraform.tfvars.example`](../../use-cases/gke-artifact-registry/terraform.tfvars.example)
as a template for option 2 — copy it to `terraform.tfvars` (gitignored) and fill in real
values.

### An unused variable, on purpose

Notice `service_name` and `k8s_version` in `variables.tf` — both declared, neither
referenced by any resource in `main.tf`. This isn't a mistake left in for you to "fix";
it's kept as an honest example of something you'll see constantly in real repos:
variables that accumulate as infrastructure evolves and outlive the code that used them.
`terraform validate` won't warn you about this — catching genuinely dead variables is a
code-review concern, not something Terraform enforces.

## The HCL type system

Terraform's types, all usable in a `variable` block's `type` argument:

| Type | Example | Notes |
| --- | --- | --- |
| `string` | `"us-east1"` | |
| `number` | `3` | Integers and floats both |
| `bool` | `true` | |
| `list(TYPE)` | `list(string)` | Ordered, indexable by number |
| `set(TYPE)` | `set(string)` | Unordered, no duplicates |
| `map(TYPE)` | `map(string)` | Keyed by string |
| `object({...})` | `object({ name = string, size = number })` | Fixed set of named attributes, each with its own type |
| `tuple([...])` | `tuple([string, number, bool])` | Fixed-length, each position its own type |
| `any` | — | Escape hatch — skips type checking. Avoid unless genuinely necessary. |

This use case only needs `string`, `number`, and `bool` — every variable takes a single
scalar value. A more complex config (e.g. one of the [`templates/`](../../templates/) in
this repo) will reach for `list`/`map`/`object` when a single input needs internal
structure — for example, a list of firewall rules, each an object with its own ports and
source ranges.

## Outputs: exposing values after apply

From [`use-cases/gke-artifact-registry/output.tf`](../../use-cases/gke-artifact-registry/output.tf):

```hcl
output "cluster_name" {
  value = var.cluster_name
}
```

Outputs serve two audiences: a human running `terraform output` to see what got deployed,
and other automation — CI/CD scripts, or another Terraform config reading this one's
state via `terraform_remote_state` — that needs to consume the value programmatically.

Every output in this use case just echoes back an input variable, which is a common
enough pattern (useful for scripts that don't want to re-read `variables.tf`), but
outputs are more powerful than that — they can expose *computed* or *provider-assigned*
values that never existed as an input, like a resource's auto-generated ID or IP address.
Notice this use case's outputs do **not** expose the cluster's API endpoint or CA
certificate — the values you'd actually need to `kubectl` into it. That's a real gap: a
production version of this config would likely add:

```hcl
output "cluster_endpoint" {
  value     = google_container_cluster.primary.endpoint
  sensitive = true # the endpoint alone isn't secret, but marking cluster
                    # connection details sensitive avoids them appearing
                    # in plain text in CI logs by habit
}
```

## Locals: named expressions, not inputs

`locals` aren't inputs (no one overrides them from outside) and aren't outputs (they're
not automatically exposed) — they're just named expressions, useful for avoiding
repetition or giving a complex expression a readable name. This use case doesn't declare
any `locals` block, but here's a natural one it *could* add, since `"cloud-run-artifact-registry"`
and the service account email pattern are values referenced more than once in spirit
(the image push path and the IAM member):

```hcl
locals {
  artifact_registry_url = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.default.repository_id}"
}

output "artifact_registry_url" {
  value = local.artifact_registry_url
  # e.g. "us-east1-docker.pkg.dev/your-gcp-project-id/cloud-run-artifact-registry" —
  # the exact string a `docker push` target needs, computed once instead of
  # reassembled by hand wherever it's needed.
}
```

Referenced as `local.artifact_registry_url`, the same way `var.project_id` is referenced
as a variable — the only difference is `locals` are defined *inside* the config, not
supplied from outside it.

## Check your understanding

1. Why are `service_name` and `k8s_version` in `variables.tf` left in rather than deleted,
   and what does `terraform validate` do (or not do) about unused variables?
2. What's the actual difference between a `variable` and a `local` — if both can hold a
   string, when would you reach for one over the other?
3. This use case's outputs never expose the GKE cluster's endpoint. What's the practical
   consequence of that gap for someone trying to `kubectl` into the cluster after
   `terraform apply`?

See [`docs/interview-prep/basic-questions.md`](../interview-prep/basic-questions.md) and
[`docs/cheatsheets/hcl-syntax.md`](../cheatsheets/hcl-syntax.md).

**Previous:** [05 — Artifact Registry & Container Management](./05-artifact-registry.md)
**Next:** [07 — The Full Terraform Workflow](./07-terraform-workflow.md)
