# =============================================================================
# This repo's working Terraform configuration has moved.
# =============================================================================
#
# The real, deployable config now lives at:
#
#     use-cases/gke-artifact-registry/
#
# Run `terraform init`, `plan`, `apply`, `destroy` from THAT directory, not
# from here — it has its own backend block, variables, and README with setup
# instructions. This root directory is kept only as an entry point/pointer
# so the repo's top-level `README.md` has somewhere obvious to link to.
#
# Why the move: this repo is now a learning hub (see ../README.md) with the
# original infrastructure preserved as a fully-commented reference example
# under use-cases/, plus tutorials, cheat sheets, interview prep, and
# reusable templates that all point back to that one canonical example.
#
# Files still sitting in this root directory (account.json, kubeconfig,
# terraform.tfstate*, .terraform/) are untouched leftovers from before the
# move and are gitignored — see ../.gitignore. They are not read by
# anything anymore now that the backend/provider config has moved with
# main.tf; they're kept in place rather than deleted in case you still need
# them (e.g. account.json is the same credentials file the new location
# also expects you to provide).
# =============================================================================
