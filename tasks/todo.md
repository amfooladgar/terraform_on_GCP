# Todo: Terraform-on-GCP Learning Hub

Plan: `./plan.md` · Spec: `../SPEC.md`

## 1. Annotated use case (`use-cases/gke-artifact-registry/`)

- [ ] Task: Create `use-cases/gke-artifact-registry/main.tf` — copy of root `main.tf`,
      genericized values, block-header + inline comments on every resource (provider,
      GCS state bucket, backend, GKE cluster, node pool, artifact registry, IAM binding)
  - Acceptance: every resource block has a header comment explaining purpose + an inline
    comment on each non-obvious argument, per the list in SPEC.md's Objective section
  - Verify: `terraform fmt -check` and `terraform validate` pass in the directory
  - Files: `use-cases/gke-artifact-registry/main.tf`
- [ ] Task: Create `use-cases/gke-artifact-registry/variables.tf` — every variable
      commented (what it controls, why this default/placeholder, type notes)
  - Acceptance: all 9 variables have a comment; defaults are placeholders, not real values
  - Verify: `terraform validate`
  - Files: `use-cases/gke-artifact-registry/variables.tf`
- [ ] Task: Create `use-cases/gke-artifact-registry/output.tf` — every output commented
      (who consumes it, why exposed, how to use downstream)
  - Acceptance: all 5 outputs commented
  - Verify: `terraform validate`
  - Files: `use-cases/gke-artifact-registry/output.tf`
- [ ] Task: Create `use-cases/gke-artifact-registry/terraform.tfvars.example` — placeholder
      real-value template the user copies to `terraform.tfvars` (gitignored) and fills in
  - Acceptance: one line per variable that needs a real value, with a comment
  - Files: `use-cases/gke-artifact-registry/terraform.tfvars.example`
- [ ] Task: Write `use-cases/gke-artifact-registry/README.md` — overview, architecture
      summary, prerequisites, how to run (`terraform init/plan/apply` from this directory)
  - Files: `use-cases/gke-artifact-registry/README.md`
- [ ] Task: Write `use-cases/gke-artifact-registry/architecture.md` — text-based diagram:
      GKE Cluster → Node Pool → Artifact Registry, plus IAM and State Storage relationships
  - Files: `use-cases/gke-artifact-registry/architecture.md`
- [ ] Task: Trim root `main.tf`/`variables.tf`/`output.tf` to a pointer explaining the
      config moved to `use-cases/gke-artifact-registry/` and that's where to run Terraform
  - Acceptance: root no longer contains real backend/resource blocks; clearly points
    to the new location; does not touch `.terraform/`, `terraform.tfstate*`,
    `account.json`, `kubeconfig`
  - Files: `main.tf`, `variables.tf`, `output.tf`

## 2. `.gitignore`

- [ ] Task: Create root `.gitignore` covering all patterns listed in SPEC.md deliverable 2
      plus `terraform.tfvars` (not `.example`)
  - Verify: `git check-ignore` (or manual pattern check) against each listed file
  - Files: `.gitignore`

## 3. Top-level `README.md`

- [ ] Task: Rewrite root `README.md` — project overview, links to use case, all 7
      tutorials, all 5 cheat sheets, interview prep, templates, examples; quick start
  - Files: `README.md`

## 4. `docs/tutorial/` (7 modules)

- [ ] 01-terraform-fundamentals.md — HCL basics, using this repo's files as examples
- [ ] 02-gcp-provider-and-auth.md — provider block, credentials file vs ADC vs env vars
- [ ] 03-remote-state-gcs-backend.md — backend block, state bucket resource, prefix
- [ ] 04-gke-cluster-and-node-pools.md — cluster + node pool resources
- [ ] 05-artifact-registry.md — registry + IAM binding resources
- [ ] 06-variables-outputs-locals-types.md — variables.tf/output.tf, HCL types
- [ ] 07-terraform-workflow.md — init/plan/apply/destroy walkthrough on the use case
  - Each: quotes real snippets from `use-cases/gke-artifact-registry/`, "What you'll
    learn" intro + "Check your understanding" close
  - Files: `docs/tutorial/0N-*.md`

## 5. `docs/cheatsheets/` (5 files)

- [ ] terraform-commands.md
- [ ] hcl-syntax.md
- [ ] gcp-resources.md
- [ ] state-management.md
- [ ] troubleshooting.md (top 20 errors)
  - Files: `docs/cheatsheets/*.md`

## 6. `docs/interview-prep/` (55 Q&A, 4 files)

- [ ] basic-questions.md — 15 Q&A
- [ ] intermediate-questions.md — 15 Q&A
- [ ] advanced-questions.md — 15 Q&A
- [ ] scenario-questions.md — 10 Q&A
  - Acceptance: answers are substantive (2-5 sentences, the "why"), reference the use
    case where relevant
  - Files: `docs/interview-prep/*.md`

## 7. `templates/` (6 templates)

- [ ] gcp-vpc-network/
- [ ] gcp-cloud-run/
- [ ] gcp-cloud-sql/
- [ ] gcp-iam-service-account/
- [ ] gcp-cloud-functions/
- [ ] gcp-gke-full-stack/
  - Each: `main.tf`, `variables.tf`, `outputs.tf`, `README.md`, genericized values
  - Verify: `terraform validate` standalone in each template directory
  - Files: `templates/<name>/*`

## 8. `examples/this-repo-explained.md`

- [ ] Line-by-line annotated walkthrough of the final use-case code
  - Files: `examples/this-repo-explained.md`
