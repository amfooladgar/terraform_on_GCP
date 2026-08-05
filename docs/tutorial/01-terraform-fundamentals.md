# 01 — Terraform Fundamentals & HCL Basics

**What you'll learn:** what Terraform is and why it exists, the core HCL (HashiCorp
Configuration Language) syntax you'll see in every `.tf` file, and a first read of this
repo's use case with just enough vocabulary to follow along.

## What problem Terraform solves

Before infrastructure-as-code, provisioning cloud resources meant clicking through a
console (error-prone, unrepeatable, undocumented) or writing imperative scripts
(`gcloud container clusters create ...`) that describe *steps*, not *end state* — they
don't know how to safely handle "this cluster already exists but with the wrong machine
type."

Terraform is **declarative**: you describe the infrastructure you want to exist, and
Terraform figures out the steps (create, update in place, or destroy-and-recreate) to get
from the current state to that description. Run the same configuration twice and nothing
changes the second time — that property is called **idempotency**.

## HCL building blocks

Every Terraform file is built from a small number of syntax elements. Here's each one,
pulled directly from [`use-cases/gke-artifact-registry/main.tf`](../../use-cases/gke-artifact-registry/main.tf).

### Blocks

A block has a type, zero or more labels, and a body in `{ }`:

```hcl
resource "google_container_cluster" "primary" {
  name     = var.cluster_name
  location = var.region
}
```

- `resource` — the block **type**. Other types you'll see in this repo: `provider`,
  `variable`, `output`, `terraform` (with a nested `backend` block).
- `"google_container_cluster"` and `"primary"` — the block's **labels**. For a `resource`
  block, the first label is always the resource type (which GCP thing to create — this
  one comes from the `google` provider), and the second is a name *you* choose, used to
  refer to this specific instance elsewhere in the config.
- Everything inside `{ }` is the block's **body**: a set of arguments (`name = ...`) and
  possibly nested blocks (like `versioning { }` inside the state bucket resource).

### Arguments and expressions

`name = var.cluster_name` is an **argument**: an identifier, `=`, and an **expression**.
Expressions can be:

- **Literals**: `"STANDARD"` (string), `true` (bool), `1` (number)
- **References**: `var.region` (a variable), `google_container_cluster.primary.name` (an
  attribute of another resource — this is how Terraform figures out dependency order)
- **Interpolations inside strings**: not used directly in this repo's main.tf, but you'll
  see the syntax elsewhere as `"${var.project_id}-suffix"`

### Resource addressing

`google_container_cluster.primary` — `<TYPE>.<NAME>` — is how every other part of the
config (and the Terraform CLI, e.g. `terraform state show
google_container_cluster.primary`) refers to this specific resource instance.

## A first read of the use case

Open [`use-cases/gke-artifact-registry/main.tf`](../../use-cases/gke-artifact-registry/main.tf)
alongside this tutorial. At the top is a comment block explaining the whole file's
purpose — that's a pattern worth adopting in your own configs: a short "what and why"
before the "how."

Scanning down, you'll recognize the shape now even before understanding GCP specifics:

- One `provider "google" { }` block — configuration for *how* to talk to GCP (module 02)
- One `resource "google_storage_bucket" "state" { }` and a `terraform { backend "gcs" {
  } }` — remote state storage (module 03)
- One `resource "google_container_cluster" "primary" { }` and one
  `resource "google_container_node_pool" "primary_nodes" { }` — the Kubernetes cluster
  (module 04)
- One `resource "google_artifact_registry_repository" "default" { }` and one
  `resource "google_artifact_registry_repository_iam_binding" "default" { }` — container
  image storage and access (module 05)

Every value that isn't a literal (`var.project_id`, `var.region`, ...) is a variable —
covered fully in module 06, declared in
[`variables.tf`](../../use-cases/gke-artifact-registry/variables.tf).

## Check your understanding

1. Why is Terraform described as "declarative" rather than "imperative," and what
   practical difference does that make when you run the same config twice?
2. In `resource "google_container_cluster" "primary"`, which part is the resource *type*
   and which is the resource *name*, and where would you use `google_container_cluster.primary`
   elsewhere in the config?
3. What tells Terraform that the node pool resource must be created *after* the cluster
   resource, given nothing in this repo explicitly orders them?

See [`docs/interview-prep/basic-questions.md`](../interview-prep/basic-questions.md) for
answers to questions like these, phrased as they'd come up in an interview.

**Next:** [02 — GCP Provider Configuration & Authentication Methods](./02-gcp-provider-and-auth.md)
