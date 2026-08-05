# Plan: Terraform-on-GCP Learning Hub

Source spec: `../SPEC.md`

## Implementation order

Sequential, with a review checkpoint after each numbered deliverable (per user's pacing
choice). Later deliverables (tutorials, cheat sheets, interview prep, examples) quote and
reference deliverable 1, so it must land first and stay stable before anything else is
written against it.

1. **Annotated use case** (`use-cases/gke-artifact-registry/`) + root pointer trim —
   foundational; everything downstream cites this code verbatim. Includes genericizing
   values and the `terraform.tfvars.example` pattern.
2. **`.gitignore`** — small, independent, but should land before anyone runs Terraform
   from the new use-case directory (protects `terraform.tfvars`, state, credentials).
3. **Top-level `README.md`** — navigation hub; drafted last-ish structurally but needs
   deliverable 1's final paths, so do it right after 1+2 while structure is fresh, then
   keep it as a live index updated as later deliverables land.
4. **`docs/tutorial/` (7 modules)** — depends on deliverable 1 being final (quotes code).
5. **`docs/cheatsheets/` (5 files)** — mostly independent reference material; light
   dependency on deliverable 1 for GCP-resource examples.
6. **`docs/interview-prep/` (55 Q&A, 4 files)** — some answers reference the use case
   directly (e.g. "why did we set X in this repo's cluster block").
7. **`templates/` (6 templates)** — independent of the use case content-wise, but follows
   the same commenting/style conventions established in deliverable 1.
8. **`examples/this-repo-explained.md`** — depends on deliverable 1 being final; written
   last since it's the most detailed line-by-line walkthrough.

## Risks / mitigations

- **Drift between docs and source of truth**: tutorials/cheatsheets/examples quote code
  from `use-cases/gke-artifact-registry/`. Mitigation: write deliverable 1 completely and
  get it reviewed/frozen before quoting it anywhere else.
- **Real credentials leaking into tracked files**: mitigated by genericizing values in
  every new file (Decision #2 in spec) and shipping `.gitignore` early (deliverable 2,
  right after 1).
- **Root config change breaking the user's real deployment workflow**: mitigated by never
  running apply/destroy/state commands, only `terraform validate`/`fmt` for syntax
  sanity-checks, and by leaving `account.json`/`kubeconfig`/tfstate files untouched in
  place at root.
- **Scope/volume**: 55 Q&A + 7 tutorials + 5 cheat sheets + 6 templates is a lot of
  content to keep coherent. Mitigation: checkpoint after each deliverable (user's choice)
  rather than generating everything then reviewing once.

## Verification checkpoints

After each deliverable: `terraform fmt -check` + `terraform validate` on any new `.tf`
files, manual read-through for comment coverage / cross-reference accuracy, then pause for
user review before starting the next deliverable.
