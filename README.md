# Terraform on GCP — Learning Hub

[![Terraform CI](https://github.com/<your-github-username>/<your-repo-name>/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/<your-github-username>/<your-repo-name>/actions/workflows/terraform-ci.yml)

> Replace `<your-github-username>/<your-repo-name>` above (and only there) once this repo
> is pushed to GitHub — the badge and its link both need the real slug to resolve. The
> workflow itself (`.github/workflows/terraform-ci.yml`) needs no changes; it starts
> running automatically on the first push to `main`.

A self-contained way to learn Terraform on Google Cloud by studying **one real,
fully-annotated deployment** — a GKE cluster + Artifact Registry — and working outward
from it into tutorials, cheat sheets, interview prep, and reusable starter templates.

Everything here traces back to the same source of truth:
[`use-cases/gke-artifact-registry/`](./use-cases/gke-artifact-registry/). Tutorials quote
its code directly, interview answers reference its design decisions, and the templates
follow the same commenting style. Read that directory first if you only have time for one
thing.

## Quick start

```bash
cd use-cases/gke-artifact-registry
cat README.md   # setup + how to run this use case
```

New to Terraform entirely? Start at
[`docs/tutorial/01-terraform-fundamentals.md`](./docs/tutorial/01-terraform-fundamentals.md)
instead — the tutorials assume no prior knowledge and build up to the full use case.

## Map of the repo

### 📦 The use case — start here

| Path | What it is |
| --- | --- |
| [`use-cases/gke-artifact-registry/`](./use-cases/gke-artifact-registry/) | The canonical, fully-commented Terraform config (GKE + Artifact Registry + remote state). Everything else in this repo refers back to it. |
| [`examples/this-repo-explained.md`](./examples/this-repo-explained.md) | A line-by-line annotated walkthrough of that use case, for a deeper read than the inline comments alone. |

### 📖 Tutorials — learn by reading real code

Seven modules under [`docs/tutorial/`](./docs/tutorial/), each built around a piece of
the use case above:

1. [Terraform fundamentals & HCL basics](./docs/tutorial/01-terraform-fundamentals.md)
2. [GCP provider configuration & authentication methods](./docs/tutorial/02-gcp-provider-and-auth.md)
3. [Remote state with a GCS backend](./docs/tutorial/03-remote-state-gcs-backend.md)
4. [GKE cluster & managed node pools](./docs/tutorial/04-gke-cluster-and-node-pools.md)
5. [Artifact Registry & container image management](./docs/tutorial/05-artifact-registry.md)
6. [Variables, outputs, locals, and data types](./docs/tutorial/06-variables-outputs-locals-types.md)
7. [The full Terraform workflow: init/plan/apply/destroy](./docs/tutorial/07-terraform-workflow.md)

### 🗂️ Cheat sheets — quick reference while you work

Five references under [`docs/cheatsheets/`](./docs/cheatsheets/):

| Cheat sheet | Covers |
| --- | --- |
| [`terraform-commands.md`](./docs/cheatsheets/terraform-commands.md) | Every important CLI command, flags, and examples |
| [`hcl-syntax.md`](./docs/cheatsheets/hcl-syntax.md) | Types, expressions, functions, loops, conditionals |
| [`gcp-resources.md`](./docs/cheatsheets/gcp-resources.md) | Common `google_*` resources and their required/optional args |
| [`state-management.md`](./docs/cheatsheets/state-management.md) | `terraform state` subcommands, import, taint, untaint, refresh |
| [`troubleshooting.md`](./docs/cheatsheets/troubleshooting.md) | Top 20 common errors, causes, and fixes |

### 🎤 Interview prep — 55 Q&A

Four files under [`docs/interview-prep/`](./docs/interview-prep/), answers written to
reference the use case's actual design decisions:

| File | Level | Count |
| --- | --- | --- |
| [`basic-questions.md`](./docs/interview-prep/basic-questions.md) | Junior / entry-level | 15 |
| [`intermediate-questions.md`](./docs/interview-prep/intermediate-questions.md) | Mid-level | 15 |
| [`advanced-questions.md`](./docs/interview-prep/advanced-questions.md) | Senior / staff-level | 15 |
| [`scenario-questions.md`](./docs/interview-prep/scenario-questions.md) | Real-world scenarios | 10 |

### 🧱 Templates — reusable starting points

Six self-contained, `terraform validate`-clean starter modules under
[`templates/`](./templates/), each with its own `main.tf` / `variables.tf` / `outputs.tf`
/ `README.md`:

- [`gcp-vpc-network/`](./templates/gcp-vpc-network/)
- [`gcp-cloud-run/`](./templates/gcp-cloud-run/)
- [`gcp-cloud-sql/`](./templates/gcp-cloud-sql/)
- [`gcp-iam-service-account/`](./templates/gcp-iam-service-account/)
- [`gcp-cloud-functions/`](./templates/gcp-cloud-functions/)
- [`gcp-gke-full-stack/`](./templates/gcp-gke-full-stack/)

## Repo layout

```text
.
├── README.md                        ← you are here
├── SPEC.md                          ← spec this learning hub was built from
├── .gitignore
├── .github/workflows/               ← CI: fmt + validate on every push/PR
├── main.tf, variables.tf, output.tf ← pointer stubs; real config moved (see below)
├── use-cases/
│   └── gke-artifact-registry/       ← the canonical annotated use case + real, working config
├── docs/
│   ├── tutorial/                    ← 7 modules
│   ├── cheatsheets/                 ← 5 references
│   └── interview-prep/              ← 55 Q&A across 4 files
├── templates/                       ← 6 reusable starter modules
└── examples/
    └── this-repo-explained.md       ← line-by-line walkthrough
```

## A note on the root `.tf` files

`main.tf`, `variables.tf`, and `output.tf` at the repo root are **pointer stubs**, not a
working config — the real, deployable version (and everywhere you should actually run
`terraform init/plan/apply`) lives in
[`use-cases/gke-artifact-registry/`](./use-cases/gke-artifact-registry/). They're kept as
short pointers rather than removed so anyone who clones the repo and opens `main.tf`
first still finds their way to the right place.

## Continuous Integration

[`.github/workflows/terraform-ci.yml`](./.github/workflows/terraform-ci.yml) runs
`terraform fmt -check` and `terraform validate` against every self-contained root
module in this repo — the use case and all 6 templates — on every push/PR to `main`
that touches a `.tf` file. It never runs `plan` or `apply`, and needs no real GCP
credentials: it's a syntax/style gate, not a deployment pipeline. See
[`docs/tutorial/07-terraform-workflow.md`](./docs/tutorial/07-terraform-workflow.md) for
what `fmt` and `validate` actually check.

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.5
- [`gcloud` CLI](https://cloud.google.com/sdk/docs/install)
- A GCP project with billing enabled

See [`use-cases/gke-artifact-registry/README.md`](./use-cases/gke-artifact-registry/README.md#prerequisites)
for the full list of required APIs and setup steps.
