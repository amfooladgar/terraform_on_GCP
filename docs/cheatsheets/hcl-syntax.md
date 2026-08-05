# Cheat Sheet: HCL Syntax

Complete reference for the HashiCorp Configuration Language constructs you'll meet in
Terraform. Fundamentals: [`docs/tutorial/01-terraform-fundamentals.md`](../tutorial/01-terraform-fundamentals.md).

## Types

| Type | Example |
| --- | --- |
| `string` | `"us-east1"` |
| `number` | `3`, `2.5` |
| `bool` | `true`, `false` |
| `list(TYPE)` | `["a", "b", "c"]` — ordered, index with `[0]` |
| `set(TYPE)` | unordered, no duplicates |
| `map(TYPE)` | `{ dev = "e2-micro", prod = "e2-standard-4" }` — index with `["dev"]` |
| `object({...})` | `object({ name = string, size = number })` — fixed named attributes |
| `tuple([...])` | `tuple([string, number, bool])` — fixed length, per-position types |
| `any` | skips type checking — avoid unless genuinely necessary |
| `null` | absence of a value — valid for any type |

## Blocks and arguments

```hcl
resource "google_compute_instance" "example" {  # type, labels..., body
  name         = "vm-1"        # argument = expression
  machine_type = "e2-medium"

  network_interface {          # nested block, no label needed here
    network = "default"
  }
}
```

## References

```hcl
var.project_id                              # a variable
local.artifact_registry_url                 # a local
google_container_cluster.primary.name       # an attribute of another resource
data.google_project.current.number          # an attribute of a data source
each.key, each.value                        # inside a for_each block
count.index                                  # inside a count block
```

## String interpolation and heredocs

```hcl
"${var.region}-docker.pkg.dev/${var.project_id}/repo"   # interpolation

startup_script = <<-EOT
  #!/bin/bash
  echo "project: ${var.project_id}"
EOT
```

## Conditionals (ternary)

```hcl
machine_type = var.environment == "prod" ? "n2-standard-4" : "e2-small"

deletion_protection = var.environment == "prod" ? true : false
```

## Loops: `count`

Creates N near-identical copies, indexed `0..N-1`. Best for simple repetition where
instances are interchangeable.

```hcl
resource "google_compute_instance" "worker" {
  count        = 3
  name         = "worker-${count.index}"
  machine_type = "e2-medium"
}
# addresses: google_compute_instance.worker[0], [1], [2]
```

Caveat: removing an item from the middle of a `count`-driven list shifts every
subsequent index, which Terraform sees as destroy-and-recreate for everything after the
removed item. Prefer `for_each` when items aren't truly interchangeable.

## Loops: `for_each`

Creates one instance per entry in a map or set, keyed by a stable identifier instead of a
numeric index — removing one entry only affects that one resource.

```hcl
variable "repositories" {
  type    = map(string)
  default = {
    backend  = "DOCKER"
    frontend = "DOCKER"
  }
}

resource "google_artifact_registry_repository" "repos" {
  for_each      = var.repositories
  repository_id = each.key
  format        = each.value
  location      = var.region
  project       = var.project_id
}
# addresses: google_artifact_registry_repository.repos["backend"], ["frontend"]
```

## `for` expressions

Transform a collection into another collection — not a resource loop, an expression.

```hcl
[for r in ["us-east1", "us-west1"] : upper(r)]
# ["US-EAST1", "US-WEST1"]

{for name, size in var.machine_sizes : name => upper(size)}
# transforms a map's values

[for r in var.repositories : r if r != "legacy"]   # with a filter condition
```

## Splat expressions

```hcl
google_compute_instance.worker[*].name   # list of every "name" attribute,
                                          # across all `count` instances
```

## `dynamic` blocks

Generates repeated *nested* blocks (not top-level resources) from a collection — for
arguments like a resource's repeated `node_config` sub-blocks or firewall `allow` rules.

```hcl
dynamic "allow" {
  for_each = var.firewall_rules
  content {
    protocol = allow.value.protocol
    ports    = allow.value.ports
  }
}
```

## Common built-in functions

| Category | Examples |
| --- | --- |
| String | `upper()`, `lower()`, `trim()`, `split()`, `join()`, `format()`, `replace()`, `substr()` |
| Collection | `length()`, `concat()`, `merge()`, `contains()`, `keys()`, `values()`, `flatten()`, `distinct()` |
| Numeric | `min()`, `max()`, `ceil()`, `floor()`, `abs()` |
| Encoding | `jsonencode()`, `jsondecode()`, `base64encode()`, `base64decode()`, `yamlencode()` |
| Type conversion | `tostring()`, `tonumber()`, `tolist()`, `tomap()`, `toset()` |
| Filesystem | `file()`, `templatefile()`, `fileexists()` |
| Date/time | `timestamp()`, `formatdate()`, `timeadd()` |

Try any of these live: `terraform console`.

## `variable` block full shape

```hcl
variable "machine_type" {
  type        = string
  default     = "e2-standard-2"
  description = "Machine type for GKE nodes"
  sensitive   = false   # true hides the value from plan/apply output and logs

  validation {
    condition     = contains(["e2-small", "e2-standard-2", "e2-standard-4"], var.machine_type)
    error_message = "machine_type must be one of: e2-small, e2-standard-2, e2-standard-4."
  }
}
```

(This use case's `variables.tf` doesn't use `validation` blocks — see the comment on
`project_id` there for why: some inputs are already validated by the underlying API, so
a duplicate check is unnecessary maintenance overhead.)
