# Interview Prep: Basic Questions (Junior / Entry-Level)

15 questions covering Terraform fundamentals. Answers reference
[`use-cases/gke-artifact-registry/`](../../use-cases/gke-artifact-registry/) where a
concrete example helps. See also [`docs/tutorial/`](../tutorial/) for the full walkthroughs
these are drawn from.

---

**Q1: What is Terraform, and what problem does it solve?**

A: Terraform is an infrastructure-as-code tool that lets you describe cloud resources
declaratively in configuration files, then creates, updates, or destroys real
infrastructure to match that description. It solves the problems of manual console
clicking (unrepeatable, undocumented, error-prone) and imperative scripts (which describe
steps, not desired end state, so they don't know how to safely reconcile "this already
exists but is configured wrong"). Terraform compares your declared config against
recorded state and computes the minimal diff needed.

---

**Q2: What is a Terraform provider?**

A: A plugin that translates Terraform's generic resource lifecycle (create, read,
update, delete) into calls against a specific API. This repo uses the `hashicorp/google`
provider, declared implicitly by using `google_*` resources and pinned to an exact
version in `.terraform.lock.hcl` after `terraform init`. Other clouds/services (AWS,
Azure, Kubernetes, GitHub) have their own providers, and a single config can use several
at once.

---

**Q3: What's the difference between a `resource` and a `data` source?**

A: A `resource` block tells Terraform to *create and manage* something — Terraform owns
its lifecycle and will create, update, or destroy it as the config changes. A `data`
block *reads* information about something that already exists (managed by this config,
another config, or created outside Terraform entirely) without taking ownership of it —
useful for referencing, say, an existing VPC network or project metadata you don't want
this config to manage.

---

**Q4: What is Terraform state, and why does Terraform need it?**

A: State is a JSON record of what Terraform created last time, mapping each resource
address (like `google_container_cluster.primary`) to its real-world attributes —
including values the provider generates that were never in your config (like an
auto-assigned endpoint IP). Without it, Terraform would have no way to know whether an
existing GCP resource is "the one it manages" versus something created by hand, and every
plan would either try to recreate everything or require manual reconciliation.

---

**Q5: What's the difference between `terraform plan` and `terraform apply`?**

A: `plan` compares your config against current state (refreshing against real
infrastructure first) and shows exactly what would change — creates, updates,
destroys, or replacements — without touching anything. `apply` does the same comparison,
shows you that same diff, and then (after you confirm) actually executes it against real
infrastructure. Always review a `plan` before applying it.

---

**Q6: What does `terraform init` do?**

A: It reads the `backend` block to connect to remote state storage (in this repo, a GCS
bucket), and downloads/pins the provider plugins the config requires, recording the exact
versions used in `.terraform.lock.hcl`. It must be re-run whenever the backend
configuration or required providers change, and is always the first command you run in a
fresh clone of a Terraform repo.

---

**Q7: What are input variables, and how do you set their values?**

A: A `variable` block declares a named, typed input the config accepts — see
[`use-cases/gke-artifact-registry/variables.tf`](../../use-cases/gke-artifact-registry/variables.tf)
for examples like `project_id` (string) and `min_node_count` (number). Values can come
from, in increasing order of precedence: the `default` in the block, a `terraform.tfvars`
file, a `-var-file` flag, a `-var` flag, or a `TF_VAR_*` environment variable.

---

**Q8: What are outputs, and who uses them?**

A: `output` blocks expose values after `apply` — for a human running `terraform output`
to see what got deployed, and for automation (CI/CD scripts, or another Terraform config
reading this one's state via `terraform_remote_state`) that needs those values
programmatically. See
[`use-cases/gke-artifact-registry/output.tf`](../../use-cases/gke-artifact-registry/output.tf),
where e.g. `cluster_name` is exposed so a CI step can run
`gcloud container clusters get-credentials $(terraform output -raw cluster_name)`.

---

**Q9: Name a few HCL data types and give an example of each.**

A: `string` (`"us-east1"`), `number` (`3`), `bool` (`true`), `list(string)`
(`["a", "b"]`), `map(string)` (`{ dev = "e2-micro" }`), and `object({...})` for a fixed
set of named, typed attributes. This use case's variables only need `string`, `number`,
and `bool` since every input is a single scalar value — more complex configs reach for
`list`/`map`/`object` when an input needs internal structure.

---

**Q10: What does `terraform destroy` do, and when would you use it?**

A: It computes what it would take to remove every resource this config manages, shows
you that plan, and — after confirmation — tears it all down. Useful for tearing down
temporary/learning environments (like this use case, which sets
`deletion_protection = false` specifically to allow this), or decommissioning
infrastructure that's no longer needed. It should never be run against production
infrastructure without deliberate, reviewed intent.

---

**Q11: What does "idempotent" mean in the context of Terraform, and why does it matter?**

A: Running the same configuration against the same infrastructure repeatedly produces the
same end result — the second and third `apply` make no changes if nothing in the config
or real world changed. It matters because it makes Terraform safe to re-run: you don't
need to track whether a previous apply "already ran," and CI pipelines can safely apply
on every merge without special-casing already-applied state.

---

**Q12: Why should `terraform.tfstate` never be committed to version control?**

A: State files can contain sensitive values in plaintext (generated passwords, keys,
sometimes full resource configuration including secrets passed as arguments), and
committing them creates permanent, hard-to-scrub history even if later removed. This is
also why this repo's [`.gitignore`](../../.gitignore) excludes `*.tfstate*` and instead
uses a GCS remote backend — see
[`docs/tutorial/03-remote-state-gcs-backend.md`](../tutorial/03-remote-state-gcs-backend.md).

---

**Q13: What is `.terraform.lock.hcl`, and should it be committed?**

A: It records the exact provider plugin versions Terraform resolved and downloaded during
`init`, so everyone (and CI) gets the same provider version rather than "whatever
satisfies the version constraint today." Unlike the state file, it contains no secrets
and **should** be committed — it's the provider equivalent of a lockfile like
`package-lock.json`.

---

**Q14: In this repo's use case, what's the difference between the GKE cluster resource
and the node pool resource?**

A: `google_container_cluster` provisions only the control plane — the managed Kubernetes
API server and its supporting components, which you never directly patch or SSH into.
`google_container_node_pool` provisions the actual worker VMs that run your pods. They're
separate resources so node pools can be added, replaced, or resized independently of the
cluster's own lifecycle — see
[`docs/tutorial/04-gke-cluster-and-node-pools.md`](../tutorial/04-gke-cluster-and-node-pools.md).

---

**Q15: What does `terraform fmt` do, and why run it in CI?**

A: It rewrites `.tf` files to Terraform's canonical formatting (consistent alignment and
indentation). Running `terraform fmt -check` in CI (which exits non-zero if anything
would change, without modifying files) enforces consistent style across a team without
relying on manual review comments — every `.tf` file in this repo is `fmt`-clean for
exactly this reason.
