# Spec: Terraform-on-GCP Learning Hub

## Objective

Transform this single-purpose Terraform repo (GKE cluster + Artifact Registry) into a
self-contained learning hub for Terraform on GCP. The existing infrastructure becomes an
**annotated, canonical use case** that every tutorial, cheat sheet, and interview-prep
answer references back to, rather than inventing disconnected examples.

**Audience:** the repo owner (learning/portfolio use), and anyone they later point at the
repo (e.g. a public GitHub repo used as a study reference or interview-prep artifact).

**Success looks like:** someone with no Terraform background can clone the repo, read
`README.md`, follow the 7 tutorial modules against real, working code in
`use-cases/gke-artifact-registry/`, and come out able to explain every line of that use
case, complete the interview Q&A convincingly, and bootstrap new GCP resources from the
templates.

## Tech Stack

- Terraform (HCL2), provider `hashicorp/google` (version pinned in `.terraform.lock.hcl`)
- Target platform: Google Cloud Platform (GKE, Artifact Registry, Cloud Storage, IAM;
  templates additionally cover VPC, Cloud Run, Cloud SQL, Cloud Functions, service accounts)
- Docs: Markdown only, ASCII/text diagrams (no external diagram tooling/images)
- No app code, no CI/CD in scope for this change

## Commands

No build/test tooling exists for docs. For the Terraform code itself:

```bash
Init:    terraform init
Plan:    terraform plan
Apply:   terraform apply
Destroy: terraform destroy
Format:  terraform fmt -recursive
Validate: terraform validate
```

Every new/copied `.tf` file must pass `terraform fmt -check` and `terraform validate`
(run from within its own directory, since each use-case/template is a self-contained root
module) before being considered done.

## Project Structure

```text
/
├── SPEC.md                          → this document
├── README.md                        → project navigation hub (rewritten, deliverable 3)
├── .gitignore                       → new (deliverable 2)
├── main.tf, variables.tf, output.tf → trimmed to a pointer (see Decisions below)
├── account.json, kubeconfig, *.tfstate*, .terraform/  → untouched, all gitignored
│
├── use-cases/
│   └── gke-artifact-registry/       → deliverable 1: THE canonical annotated example
│       ├── main.tf                  → full inline comments, genericized values
│       ├── variables.tf             → full inline comments
│       ├── output.tf                → full inline comments
│       ├── terraform.tfvars.example → placeholder real-value template (gitignored if renamed .tfvars)
│       ├── README.md                → use-case overview, prerequisites, how to run
│       └── architecture.md          → text-based architecture diagram
│
├── docs/
│   ├── tutorial/
│   │   ├── 01-terraform-fundamentals.md
│   │   ├── 02-gcp-provider-and-auth.md
│   │   ├── 03-remote-state-gcs-backend.md
│   │   ├── 04-gke-cluster-and-node-pools.md
│   │   ├── 05-artifact-registry.md
│   │   ├── 06-variables-outputs-locals-types.md
│   │   └── 07-terraform-workflow.md
│   ├── cheatsheets/
│   │   ├── terraform-commands.md
│   │   ├── hcl-syntax.md
│   │   ├── gcp-resources.md
│   │   ├── state-management.md
│   │   └── troubleshooting.md
│   └── interview-prep/
│       ├── basic-questions.md        (15 Q&A)
│       ├── intermediate-questions.md (15 Q&A)
│       ├── advanced-questions.md     (15 Q&A)
│       └── scenario-questions.md     (10 Q&A)
│
├── templates/
│   ├── gcp-vpc-network/{main.tf,variables.tf,outputs.tf,README.md}
│   ├── gcp-cloud-run/{...}
│   ├── gcp-cloud-sql/{...}
│   ├── gcp-iam-service-account/{...}
│   ├── gcp-cloud-functions/{...}
│   └── gcp-gke-full-stack/{...}
│
└── examples/
    └── this-repo-explained.md       → line-by-line walkthrough of the use case
```

## Code Style

**Terraform comments** — block header per resource, then inline `#` comments on
non-obvious lines. Matches the existing file's 2-space indentation. Example (target style
for `use-cases/gke-artifact-registry/main.tf`):

```hcl
# ---------------------------------------------------------------------------
# GKE PRIMARY NODE POOL
# We remove the GKE default node pool (see cluster block below) and manage
# our own so we control machine type, autoscaling, and cost (preemptible).
# ---------------------------------------------------------------------------
resource "google_container_node_pool" "primary_nodes" {
  name     = "primary-nodes"
  location = var.region
  cluster  = google_container_cluster.primary.name
  project  = var.project_id

  node_config {
    # Minimum scopes for nodes to ship logs/metrics to Cloud Operations.
    # Broader scopes (e.g. "cloud-platform") are an anti-pattern here —
    # prefer workload identity + IAM roles over legacy OAuth scopes.
    oauth_scopes = [
      "https://www.googleapis.com/auth/logging.write",
      "https://www.googleapis.com/auth/monitoring",
    ]

    preemptible  = var.preemptible  # ~60-91% cheaper, nodes can be reclaimed anytime
    machine_type = var.machine_type
  }
  ...
}
```

**Markdown docs** — H1 title, short intro paragraph, then sections. Tutorials open with
"What you'll learn" and close with "Check your understanding" (2-3 questions, answered in
the corresponding interview-prep file where applicable). Cheat sheets are tables or
fenced code blocks, skimmable, no prose padding. Interview Q&A format:

```markdown
**Q: Why do we set `remove_default_node_pool = true` on the GKE cluster?**

A: [2-5 sentence answer with the *why*, not just the *what*, referencing
   use-cases/gke-artifact-registry/main.tf where relevant]
```

## Testing Strategy

No unit tests (this is IaC + docs). Verification instead:

- Every `.tf` file (use-cases and templates) must pass `terraform fmt -check` and
  `terraform validate` in its own directory.
- Every internal Markdown link (README nav, tutorial cross-links, use-case references)
  must resolve to a real file/anchor — spot-checked manually, no linter available.
- Every code snippet quoted inside tutorials/cheatsheets must match what's actually in
  `use-cases/gke-artifact-registry/` (no drift between docs and source of truth).
- `.gitignore` correctness verified with `git status` / `git check-ignore` after files
  are (hypothetically) present — confirms account.json, tfstate, kubeconfig etc. are
  excluded.

## Decisions (resolved during spec review)

1. **Git**: repo stays un-initialized; only the `.gitignore` file is created. User will
   `git init` themselves when ready.
2. **Values in docs/use-case**: genericized. `use-cases/gke-artifact-registry/` and all
   docs use placeholders (`your-gcp-project-id`, `your-tf-state-bucket-name`,
   `terraform-sa@your-project.iam.gserviceaccount.com`, etc.) — safe to publish. Real
   values stay only in the untouched, gitignored root files.
3. **Root `.tf` files**: trimmed to a short pointer. `main.tf` becomes a header comment
   explaining the repo has moved to `use-cases/gke-artifact-registry/` as the source of
   truth, with `variables.tf`/`output.tf` either removed or reduced similarly.
   **Important operational note**: this repo currently has a configured GCS remote
   backend (a real, pre-existing state bucket) — real state may exist there. Trimming root `main.tf`
   removes the `backend "gcs"` block from the root directory, meaning `terraform` command
   run from `/` will no longer see that backend. To avoid any risk of the user
   accidentally losing track of real deployed infrastructure, the **real, deployable**
   configuration (with the user's actual project_id/bucket, supplied via a local
   gitignored `terraform.tfvars`) will live at
   `use-cases/gke-artifact-registry/`, and that is where `terraform init/plan/apply`
   should be run going forward. The root pointer file will say this explicitly. No
   `terraform destroy` or state manipulation will be run by me at any point — purely file
   moves/copies and doc writes.
4. **Delivery pacing**: checkpoint after each of the 8 deliverables below — I stop for
   review before moving to the next.

## Boundaries

- **Always do:** genericize any real project ID / bucket name / service account email
  before it lands in `use-cases/`, `docs/`, `templates/`, or `examples/`; keep
  `use-cases/gke-artifact-registry/` and the docs that reference it in sync; run
  `terraform fmt`/`validate` on every `.tf` file produced.
- **Ask first:** any change to the root `.tf` files beyond trimming to a pointer (this is
  the one step touching the "live" config layout); any `git` operations beyond creating
  `.gitignore`; deleting `account.json`/`kubeconfig`/state files (they should only ever be
  *ignored*, never deleted, since real infra may depend on them).
- **Never do:** run `terraform apply`/`destroy`/state commands against real GCP
  infrastructure; commit or echo real credentials/project identifiers into any tracked
  file; touch `.terraform/`, `terraform.tfstate*`, `account.json`, `kubeconfig` contents.

## Success Criteria

- [ ] `use-cases/gke-artifact-registry/{main,variables,output}.tf` exist, every resource
      block and variable/output has explanatory comments per the list in the original
      request, values genericized, `terraform fmt -check` and `terraform validate` pass
- [ ] `use-cases/gke-artifact-registry/README.md` and `architecture.md` exist and describe
      the deployed architecture accurately
- [ ] `.gitignore` exists at root and covers every listed pattern
- [ ] Root `main.tf`/`variables.tf`/`output.tf` trimmed to a pointer per Decision #3, with
      a clear note on where to actually run Terraform
- [ ] Top-level `README.md` links to every deliverable (use case, tutorials, cheat sheets,
      interview prep, templates, examples)
- [ ] 7 tutorial modules exist under `docs/tutorial/`, each walks through real code from
      the use case (quoted snippets match the source file verbatim)
- [ ] 5 cheat sheets exist under `docs/cheatsheets/` per the listed topics
- [ ] 55 Q&A exist under `docs/interview-prep/` split 15/15/15/10 across the four files,
      answers are substantive (not one-liners)
- [ ] 6 templates exist under `templates/`, each a self-contained root module
      (`main.tf`/`variables.tf`/`outputs.tf`/`README.md`) that passes `terraform validate`
      standalone
- [ ] `examples/this-repo-explained.md` exists, walks the use case line-by-line

## Open Questions

None outstanding — all material ambiguities were resolved in the review above. Minor
naming/wording calls (e.g. exact tutorial section headers) will be made inline during
implementation and are low-risk to adjust later.
