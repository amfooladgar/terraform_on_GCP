# Manage Infrastructure Using Terraform on Google Cloud Platform

Welcome to the interactive lab! In this lab, you will learn how to define, provision, manage, and destroy infrastructure resources on Google Cloud Platform (GCP) using HashiCorp Terraform. You will containerize a Django application, push it to GCP's Artifact Registry, set up a Google Kubernetes Engine (GKE) cluster, and deploy the application to Google Cloud Run using infrastructure as code (IaC).

All files to be edited are located in your `/usercode/` directory.

---

## 1) Getting Started

### Task 0: Get Started
Terraform is an open-source infrastructure as code (IaC) tool developed by HashiCorp. It’s designed to help users define, provision, and manage infrastructure resources and services in a declarative and efficient manner. Terraform enables version control, collaboration, and documentation of infrastructure changes, making it easier to track and manage infrastructure configurations over time.

In this project, you’ll create a simple infrastructure on GCP, including a state bucket, clusters, and nodes. You’ll also push a Docker image to the Artifact Registry and will deploy a simple application on Google Cloud Run using Terraform. To achieve this, you’ll write scripts in Terraform files that are already created for you as `.tf` files in the `/usercode/` directory of this project. For your ease, the application to be deployed on Cloud Run is also available in the `/usercode/Application/` directory.

To complete this project, you’ll execute the commands in the terminal, where all the utilities are already installed.

Note: You can open the terminal in two ways:
1. Click the terminal icon “≥” at the top of the workspace. It looks like a small command prompt symbol.
2. Open it through the menu by clicking the hamburger icon, then selecting “Terminal” followed by the “New Terminal” option.

*Note: To run the application, open a new terminal using the hamburger icon (☰) in VS Code and run the commands.*

<details>
<summary>💡 Hint</summary>

Change directory to `/usercode/Application` and use Python to start the server on port `8080` bound to all interfaces (`0.0.0.0`).
</details>

<details>
<summary>🛠️ Solution</summary>

Run the following commands in the terminal:
```bash
cd /usercode/Application
python3 manage.py runserver 0.0.0.0:8080
```
You can stop the server by pressing `Ctrl + C`.
</details>

---

### Task 1: Containerize the Application
In this task, you’ll prepare a Docker image for the web application that will be deployed on Cloud Run by the end of this project. A sample Django application that comprises a list of courses on Educative is already present in the `/usercode/Application/` directory, along with the associated `Dockerfile` file.

To complete this task, perform the following steps:
1. Log in to your Docker Hub using the CLI command.
2. Build the Docker image using the `Dockerfile` file available in the `/usercode/Application/` directory.
3. Push the image to your Docker Hub repository.

<details>
<summary>💡 Hint</summary>

Use the `docker login` command to authenticate with Docker Hub. Then, use `docker build` with a tag `-t` representing `<your_docker_username>/django-app:latest` pointing to the directory containing the Dockerfile. Finally, push the image with `docker push`.
</details>

<details>
<summary>🛠️ Solution</summary>

Run the following commands in the terminal, substituting `<your_docker_username>` with your actual Docker Hub username:
```bash
# 1. Log in to Docker Hub
docker login

# 2. Build the Docker image
docker build -t <your_docker_username>/django-app:latest /usercode/Application

# 3. Push the image to your repository
docker push <your_docker_username>/django-app:latest
```
</details>

---

### Task 2: Set Up the gcloud Service Account
As mentioned earlier, this project needs a billing account to be completed. To create an account, follow the steps provided on the Google Cloud console web page. To enable billing, follow the instructions given on the Google Cloud Buckets link.

Everything in GCloud is grouped as projects, and the associated service accounts determine the access for resource creation and deletion. Therefore, to manage and create infrastructure inside a project, Terraform requires that the service account be enabled with relevant roles guided by IAM policy bindings.

In this task, you’ll create a project on GCloud to group resources and infrastructure. Both these resources will be created using the `gcloud` CLI.

To complete this task, perform the following steps:
1. Create a project in the billing account.
2. Create a service account associated with the billing project.

<details>
<summary>💡 Hint</summary>

Use `gcloud projects create` to create the project. To make it the default project for subsequent CLI commands, set it using `--set-as-default` or `gcloud config set project`. Then, use `gcloud iam service-accounts create` to create the service account under that project.
</details>

<details>
<summary>🛠️ Solution</summary>

Run the following commands in the terminal:
```bash
# 1. Create a new Google Cloud project
gcloud projects create my-terraform-gcp-project --set-as-default

# 2. Create a service account named "terraform-sa"
gcloud iam service-accounts create terraform-sa \
  --display-name="Terraform Service Account" \
  --project=my-terraform-gcp-project
```
</details>

---

### Task 3: Set Up Authentication with the gcloud CLI
To access and interact with GCP resources securely, `gcloud` uses a service account key pair consisting of a public key and a private key. The private key is used by the service account to authenticate itself to GCP services securely, and the public key is used by GCP services to verify the authenticity of requests made by the service account.

These keys are generated as a JSON file that resides inside the working directory to authenticate the service account with `gcloud`. In this task, you’ll create a key pair for the service account and assign sufficient permission to it for accessing and creating resources in GCP. To create a key pair, you’ll use the service account that was created in Task 2.

To do this, perform the following tasks:
1. Create a service account key pair.
2. Once the keys are generated, add appropriate policy bindings on the service account.

<details>
<summary>💡 Hint</summary>

Use `gcloud iam service-accounts keys create` to generate the key file (save it as `credentials.json` or `account.json` inside `/usercode/`). Then use `gcloud projects add-iam-policy-binding` to grant the service account `roles/owner` or specific roles (e.g. Editor + Storage/GKE roles) on the project.
</details>

<details>
<summary>🛠️ Solution</summary>

Run the following commands in the terminal:
```bash
# 1. Generate the JSON private key and save it as credentials.json
gcloud iam service-accounts keys create /usercode/credentials.json \
  --iam-account=terraform-sa@my-terraform-gcp-project.iam.gserviceaccount.com \
  --project=my-terraform-gcp-project

# 2. Grant Owner role to the service account to allow it to provision all resources
gcloud projects add-iam-policy-binding my-terraform-gcp-project \
  --member="serviceAccount:terraform-sa@my-terraform-gcp-project.iam.gserviceaccount.com" \
  --role="roles/owner"
```
</details>

---

## 2) Build Infrastructure as Code (IaC)

### Task 4: Configure Variables for Terraform
Terraform uses input variables to make configurations reusable and environment-aware. These variables are typically defined in a `variables.tf` file and referenced across Terraform files using the `var` keyword.

In this task, you will define all project-wide variables in the pre-created `/usercode/variables.tf` file. Each variable should include a name, type, and default value. These variables will be used by other Terraform files later in the project.

Edit the `/usercode/variables.tf` and define variables for the following resources:
- `project_id`: This defines the name of the GCP billing project inside which the resources will be deployed.
- `region`: The region determines where the cluster and deployed services will be run.
- `state_bucket`: This is the name of the bucket that will store the state of the infrastructure.
- `cluster_name`: This defines the name of the cluster that will be created.
- `service_name`: This defines the name of the service that will be deployed on Cloud Run.
- `k8s_version`: This is the value of the Kubernetes version needed for creating the cluster.
- `min_node_count`: This is the minimum number of nodes for the cluster that will be maintained by gcloud.
- `max_node_count`: This is the maximum number of nodes for the cluster that will be maintained by gcloud.
- `machine_type`: This is required for deploying worker nodes.
- `preemptible`: This flag determines whether we need preemptible virtual machines (VMs), which are cheap.

<details>
<summary>💡 Hint</summary>

Open `/usercode/variables.tf` and define each variable using the syntax:
```hcl
variable "variable_name" {
  type    = type_here
  default = default_value
}
```
Choose appropriate types: `string` for names/regions/machine types, `number` for counts, and `bool` for preemptible.
</details>

<details>
<summary>🛠️ Solution</summary>

Write the following content into `/usercode/variables.tf`:
```hcl
variable "project_id" {
  type    = string
  default = "my-terraform-gcp-project"
}

variable "region" {
  type    = string
  default = "us-east1"
}

variable "state_bucket" {
  type    = string
  default = "my-unique-tf-state-bucket-99" # GCS bucket names must be globally unique
}

variable "cluster_name" {
  type    = string
  default = "my-gke-cluster"
}

variable "service_name" {
  type    = string
  default = "django-cloud-run-service"
}

variable "k8s_version" {
  type    = string
  default = "1.28"
}

variable "min_node_count" {
  type    = number
  default = 1
}

variable "max_node_count" {
  type    = number
  default = 3
}

variable "machine_type" {
  type    = string
  default = "e2-medium"
}

variable "preemptible" {
  type    = bool
  default = true
}
```
</details>

---

### Task 5: Configure Output for Terraform
In Terraform, `output.tf` is another commonly used file that defines output values for your infrastructure code. It’s used to define output variables that expose specific information or computed results from your Terraform configuration. These output variables can represent information about the provisioned infrastructure, such as IP addresses, URLs, resource IDs, or any other relevant data after Terraform applies the configuration.

In this task, define the output variables by specifying their names and values in the `/usercode/output.tf` file. To complete this task, define the following output variables:
- `project_id`: This is the name of the project.
- `state_bucket`: This represents the name of the storage bucket that will store the state of the infrastructure.
- `cluster_name`: This represents the name of the deployed cluster.
- `k8s_version`: This is the Kubernetes version used to deploy to the cluster.
- `region`: This is the region where all the infrastructure is deployed.

<details>
<summary>💡 Hint</summary>

Open `/usercode/output.tf` and use the following block structure for each output:
```hcl
output "output_name" {
  value = var.variable_name
}
```
Refer back to the variables you defined in Task 4.
</details>

<details>
<summary>🛠️ Solution</summary>

Write the following content into `/usercode/output.tf`:
```hcl
output "project_id" {
  value = var.project_id
}

output "state_bucket" {
  value = var.state_bucket
}

output "cluster_name" {
  value = var.cluster_name
}

output "k8s_version" {
  value = var.k8s_version
}

output "region" {
  value = var.region
}
```
</details>

---

### Task 6: Define the Provider for Terraform
In Terraform, the provider is responsible for managing and interacting with specific cloud or infrastructure platforms, such as AWS, Azure, Google Cloud, or other services like Docker, Kubernetes, or even custom APIs in a declarative and consistent manner. It is used to specify configurations, including authentication details and settings, for the cloud or infrastructure platforms you want to manage.

Each provider is implemented as a plugin that extends Terraform’s capabilities to work with a particular cloud provider, infrastructure platform, or external service. These plugins are usually distributed as separate binaries or libraries and must be installed and configured in your Terraform environment.

In this task, you’ll write the provider configuration for GCP in the `/usercode/main.tf` file placed in the `usercode/` directory. To complete this task, write the provider block that includes the following details:
- Authentication credentials
- Region
- Project ID

<details>
<summary>💡 Hint</summary>

Write a `provider "google"` block inside `/usercode/main.tf`. Specify `credentials = file("credentials.json")` (using the key file generated in Task 3) and reference the variables `var.project_id` and `var.region`.
</details>

<details>
<summary>🛠️ Solution</summary>

Add the following provider block to `/usercode/main.tf`:
```hcl
provider "google" {
  credentials = file("/usercode/credentials.json")
  project     = var.project_id
  region      = var.region
}
```
</details>

---

### Task 7: Initialize and Set Up the Infrastructure
The two fundamental Terraform commands that are used for project setup and initialization and to enact changes on your infrastructure based on your configuration are `terraform init` and `terraform apply`.

The `terraform init` command prepares your project for use with Terraform by setting up necessary components and configurations, initializing the backend configuration for storing the Terraform state, and validating the syntax and structure of your configuration files. You should run `terraform init` when you’re setting up a new Terraform project or when you’ve made changes to your configuration.

On the other hand, `terraform apply` is used to apply the changes defined in your Terraform configuration to your infrastructure. It prompts you to review and approve the execution plan to ensure that it aligns with your intentions and applies the changes to your infrastructure, creating or updating resources as specified in the plan. You should run `terraform apply` when you want to create, modify, or delete resources in your infrastructure according to your Terraform configuration.

In Task 6, we defined one resource, i.e., provider in the `/usercode/main.tf` configuration file. In this task, initialize and set up the provider.

<details>
<summary>💡 Hint</summary>

Run the initialization command from inside the `/usercode` directory. Once initialized, run the apply command to register the provider configuration.
</details>

<details>
<summary>🛠️ Solution</summary>

Execute the following commands in the terminal:
```bash
cd /usercode
terraform init
terraform apply
```
Since you only configured the provider block and no resource blocks yet, `terraform apply` will report that zero resources were added, changed, or destroyed.
</details>

---

### Task 8: Set Up a Basic Storage Bucket on GCP
In Terraform, a storage bucket such as Google Cloud Storage (GCS) is used to securely store Terraform state files to track the current state of your infrastructure and is essential for managing resources. Storage buckets can also serve as repositories for various data types, including configuration files, backups, logs, and data objects needed by your infrastructure or applications.

Since the storage bucket is part of the infrastructure, it will be defined inside the `/usercode/main.tf` file.

To complete this task, perform the following steps:
1. Define a state bucket with the resource `google_storage_bucket` named `"state"`, which uses the following parameters:
   - `name`
   - `location`
   - `project`
   - `storage_class`
   - `force_destroy`
   - `versioning`
2. Add the necessary parameters required for initialization and creation of a storage bucket.
3. Apply the changes to infrastructure.

<details>
<summary>💡 Hint</summary>

Reference the variables `var.state_bucket`, `var.region`, and `var.project_id` inside the `google_storage_bucket` block. Enable versioning with a nested `versioning` block setting `enabled = true`. Choose `"STANDARD"` for the storage class.
</details>

<details>
<summary>🛠️ Solution</summary>

1. Append the following block to `/usercode/main.tf`:
```hcl
resource "google_storage_bucket" "state" {
  name          = var.state_bucket
  location      = var.region
  project       = var.project_id
  storage_class = "STANDARD"
  force_destroy = true

  versioning {
    enabled = true
  }
}
```

2. Run the apply command in your terminal:
```bash
terraform apply
```
Type `yes` when prompted to create the bucket.
</details>

---

### Task 9: Store the Terraform State in the Backend
We have already prepared configurations for provider and state_bucket in Task 6 and 8, while in Task 7, we initialized the infrastructure. In this task, you’ll write a configuration to move the current state to the storage bucket.

To complete this task, perform the following steps:
1. Create the configuration for backend and select the appropriate type (`gcs`).
2. Complete the configuration for backend, which takes the following arguments:
   - `bucket`
   - `prefix`
   - `credentials`
3. Apply the new changes to the infrastructure.

<details>
<summary>💡 Hint</summary>

Define a `terraform` block with a nested `backend "gcs"` block. Note that variables cannot be used in a backend block; you must write the literal bucket name (the exact value of `var.state_bucket`), prefix (e.g. `"terraform/state"`), and key path. Then run `terraform init -migrate-state` or `terraform init` to migrate your state to the remote bucket.
</details>

<details>
<summary>🛠️ Solution</summary>

1. Add the backend configuration to `/usercode/main.tf` (normally placed at the top of the file):
```hcl
terraform {
  backend "gcs" {
    bucket      = "my-unique-tf-state-bucket-99" # MUST be the literal name used in var.state_bucket
    prefix      = "terraform/state"
    credentials = "/usercode/credentials.json"
  }
}
```

2. Run `terraform init` to prompt migration, then confirm with `yes` to copy local state to GCS:
```bash
terraform init
```
Confirm the migration of existing state when prompted.
</details>

---

### Task 10: Set up a Cluster on Google Kubernetes Engine (GKE)
Creating clusters on gcloud using Terraform allows you to define and manage Google Kubernetes Engine (GKE) clusters as code. This is done by writing the configuration for the resource `google_container_cluster` block. Before deploying a cluster on gcloud, it’s important to enable Kubernetes Engine API and find the valid Kubernetes `validMasterVersions`.

To complete this task, follow the steps below:
1. Enable Kubernetes Engine API using CLI.
2. Find the Kubernetes `validMasterVersions` available for your region and `project_id`.
3. Write the configuration for the resource `google_container_cluster` block.
4. Apply the infrastructure changes.

<details>
<summary>💡 Hint</summary>

First, enable the API with `gcloud services enable container.googleapis.com`.
Find versions via `gcloud container get-server-config --region=<your_region>`.
Write a `google_container_cluster` resource named `"primary"`. Set `remove_default_node_pool = true` and `initial_node_count = 1`. Pass `var.k8s_version` to `min_master_version`.
</details>

<details>
<summary>🛠️ Solution</summary>

1. Enable the GKE API:
```bash
gcloud services enable container.googleapis.com --project=my-terraform-gcp-project
```

2. Query the GKE master versions:
```bash
gcloud container get-server-config --region=us-east1 --project=my-terraform-gcp-project
```

3. Add the GKE cluster resource to `/usercode/main.tf`:
```hcl
resource "google_container_cluster" "primary" {
  name     = var.cluster_name
  location = var.region
  project  = var.project_id

  # We delete the default node pool to define a separate node pool resource
  remove_default_node_pool = true
  initial_node_count       = 1
  min_master_version       = var.k8s_version

  deletion_protection = false # Set to false to allow destroy commands
}
```

4. Apply the configuration:
```bash
terraform apply
```
Type `yes` to confirm. GKE cluster creation can take several minutes.
</details>

---

### Task 11: Deploy Worker Nodes for the GKE Cluster
Nodes represent a pool of VMs that act as workers within a GKE cluster. These nodes are used to run containerized workloads orchestrated by Kubernetes. You can define a `google_container_node_pool` resource to create and configure a group of worker nodes within a GKE cluster, setting properties like machine type, disk type, and the number of nodes.

In this task, you’ll write the configuration for `google_container_node_pool`, which consists of multiple subblocks, such as `node_config`, `management`, and `autoscaling`.

To complete this task, perform the following steps:
1. Complete the configuration of `google_container_node_pool` using all the subblocks listed above.
2. Apply the infrastructure changes.

<details>
<summary>💡 Hint</summary>

Define a `google_container_node_pool` named `"primary_nodes"`. Link it to the cluster by setting `cluster = google_container_cluster.primary.name`. Under `node_config`, configure `machine_type = var.machine_type`, `preemptible = var.preemptible`, and set `oauth_scopes` to logging/monitoring scopes. In `autoscaling`, use `var.min_node_count` and `var.max_node_count`.
</details>

<details>
<summary>🛠️ Solution</summary>

1. Add the node pool resource to `/usercode/main.tf`:
```hcl
resource "google_container_node_pool" "primary_nodes" {
  name       = "primary-nodes"
  location   = var.region
  cluster    = google_container_cluster.primary.name
  project    = var.project_id
  node_count = var.min_node_count

  node_config {
    preemptible  = var.preemptible
    machine_type = var.machine_type

    oauth_scopes = [
      "https://www.googleapis.com/auth/logging.write",
      "https://www.googleapis.com/auth/monitoring",
    ]
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  autoscaling {
    min_node_count = var.min_node_count
    max_node_count = var.max_node_count
  }
}
```

2. Run apply to deploy the node pool:
```bash
terraform apply
```
Confirm with `yes`.
</details>

---

### Task 12: Set Up a Connection with Worker Nodes
Now that the cluster and the nodes have been deployed, it’s time to connect with the cluster to find more information about the nodes.

In this task, you’ll establish a connection to the cluster. To complete this task, perform the following steps:
1. Set the `KUBECONFIG` environment variable to specify the location where the Kubernetes configuration file should be created.
2. Connect with the cluster using the `gcloud container clusters` command.
3. Create admin role bindings with the cluster using the `kubectl create clusterrolebinding` command.
4. Find the number of nodes running in the cluster at present.

<details>
<summary>💡 Hint</summary>

Set `export KUBECONFIG=/usercode/kubeconfig`. Use `gcloud container clusters get-credentials` to fetch the context. Create a clusterrolebinding using `kubectl create clusterrolebinding` mapping the user to cluster-admin. List nodes using `kubectl get nodes`.
</details>

<details>
<summary>🛠️ Solution</summary>

Run the following commands in the terminal:
```bash
# 1. Set the KUBECONFIG path
export KUBECONFIG=/usercode/kubeconfig

# 2. Get GKE cluster credentials
gcloud container clusters get-credentials my-gke-cluster \
  --region=us-east1 \
  --project=my-terraform-gcp-project

# 3. Create clusterrolebinding for admin access
kubectl create clusterrolebinding cluster-admin-binding \
  --clusterrole=cluster-admin \
  --user=$(gcloud config get-value account)

# 4. List the running worker nodes
kubectl get nodes
```
</details>

---

## 3) Deploying Application to Cloud Run

### Task 13: Enable and Create an Artifact Registry on gcloud
The Artifact Registry is a managed repository service provided by Google Cloud. It is used for storing, managing, and versioning software artifacts, dependencies, and container images. In this task, you’ll create an Artifact Repository to push the containerized image created earlier in Task 1. For this purpose, you’ll also need to bind the IAM policy to the Artifact Repository and assign roles to let you push the container to the newly created repository.

To do this, complete the following steps:
1. Create a repository using the `google_artifact_registry_repository` block.
2. Assign an IAM policy using the `google_artifact_registry_repository_iam_binding` block.
3. Apply the changes to the infrastructure.

<details>
<summary>💡 Hint</summary>

Declare `google_artifact_registry_repository` with `format = "DOCKER"`. Use `google_artifact_registry_repository_iam_binding` to bind `roles/artifactregistry.writer` role to your service account email (`serviceAccount:terraform-sa@<project_id>.iam.gserviceaccount.com`).
</details>

<details>
<summary>🛠️ Solution</summary>

1. Add the Artifact Registry and IAM binding resources to `/usercode/main.tf`:
```hcl
resource "google_artifact_registry_repository" "default" {
  project       = var.project_id
  location      = var.region
  repository_id = "cloud-run-artifact-registry"
  format        = "DOCKER"
  description   = "container image repository for the application"
}

resource "google_artifact_registry_repository_iam_binding" "default" {
  repository = google_artifact_registry_repository.default.name
  location   = var.region
  role       = "roles/artifactregistry.writer"
  project    = var.project_id

  members = [
    "serviceAccount:terraform-sa@my-terraform-gcp-project.iam.gserviceaccount.com"
  ]
}
```

2. Run apply to update the infrastructure:
```bash
terraform apply
```
Confirm with `yes`.
</details>

---

### Task 14: Push the Image to the Artifact Repository
Now that the Artifact Registry has been created and sufficient roles have been assigned to access it, you’ll push the image created in Task 1 to the repository. It’s important to note that to deploy the application to Cloud Run and to configure Docker with gcloud, you’ll need to perform authentication with gcloud first.

This is done by authorizing access to Google Cloud services using Application Default Credentials (ADC), which provide a simple way for applications and services running on Google Cloud to obtain credentials for authenticating with Google APIs.

To complete this task, perform the following steps:
1. Authenticate with gcloud application.
2. Configure gcloud for Docker authentication with the desired image type for pushing the image.
3. Pull the image from your Docker Hub repository.
4. Tag the image with an appropriate name, pointing to its location on the Artifact Registry.
5. Push the image to the Artifact Registry.

<details>
<summary>💡 Hint</summary>

Log in via `gcloud auth application-default login` (or using the service account key if preferred).
Configure docker credential helper: `gcloud auth configure-docker <region>-docker.pkg.dev`.
Pull the image: `docker pull <your_docker_username>/django-app:latest`.
Tag it: `docker tag <your_docker_username>/django-app:latest <region>-docker.pkg.dev/<project_id>/cloud-run-artifact-registry/django-app:latest`.
Push: `docker push <region>-docker.pkg.dev/<project_id>/cloud-run-artifact-registry/django-app:latest`.
</details>

<details>
<summary>🛠️ Solution</summary>

Run the following commands in your terminal, replacing `<your_docker_username>` with your actual Docker Hub username:
```bash
# 1. Authorize GCloud CLI using Application Default Credentials (ADC)
gcloud auth application-default login

# 2. Configure Docker to authenticate with GCP Artifact Registry
gcloud auth configure-docker us-east1-docker.pkg.dev

# 3. Pull the image from Docker Hub
docker pull <your_docker_username>/django-app:latest

# 4. Tag the image with GCS format (region-docker.pkg.dev/project/repo/image:tag)
docker tag <your_docker_username>/django-app:latest \
  us-east1-docker.pkg.dev/my-terraform-gcp-project/cloud-run-artifact-registry/django-app:latest

# 5. Push the tagged image to your Google Artifact Registry
docker push us-east1-docker.pkg.dev/my-terraform-gcp-project/cloud-run-artifact-registry/django-app:latest
```
</details>

---

### Task 15: Enable the Cloud Run API
The Cloud Run API allows you to interact programmatically with Cloud Run, a fully managed compute platform that enables you to deploy and run containerized applications in a serverless environment. The API allows you to perform various operations, such as deploying new services, managing revisions, and scaling applications. It’s important to enable the API before deploying the resource on Cloud Run.

In this task, you’ll enable the API using the resource `google_project_service` block, which needs the address of the API to be enabled (`run.googleapis.com`).

<details>
<summary>💡 Hint</summary>

Create a `google_project_service` resource block with `service = "run.googleapis.com"`.
</details>

<details>
<summary>🛠️ Solution</summary>

1. Add the following block to `/usercode/main.tf`:
```hcl
resource "google_project_service" "run_api" {
  project = var.project_id
  service = "run.googleapis.com"

  disable_on_destroy = false # prevent disabling API on terraform destroy
}
```

2. Apply the changes:
```bash
terraform apply
```
Confirm with `yes`.
</details>

---

### Task 16: Host Container on GCloud Run using Terraform
In this task, you’ll deploy the image pushed on the Artifact Registry to Cloud Run.

To perform this task, complete the following steps:
1. Use the `google_cloud_run_service` block resource along with the address of the image from the Artifact Repository to deploy on Cloud Run.
2. Fetch the policy binding information about the members that are allowed to send invoke requests to Cloud Run using the data block called `google_iam_policy`.
3. Assign public access to the deployed services using the resource `google_cloud_run_service_iam_policy` block.
4. Apply the changes.

<details>
<summary>💡 Hint</summary>

Create a `google_cloud_run_service` resource pointing to the container image path.
Define a `data "google_iam_policy"` block named `"noauth"` containing a single binding with `role = "roles/run.invoker"` and `members = ["allUsers"]`.
Then bind it using the `google_cloud_run_service_iam_policy` resource mapping the service name and the data block policy data.
</details>

<details>
<summary>🛠️ Solution</summary>

1. Add the following blocks to `/usercode/main.tf`:
```hcl
# Cloud Run Service configuration
resource "google_cloud_run_service" "app" {
  name     = var.service_name
  location = var.region
  project  = var.project_id

  template {
    spec {
      containers {
        image = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.default.repository_id}/django-app:latest"
      }
    }
  }

  traffic {
    percent         = 100
    latest_revision = true
  }

  depends_on = [google_project_service.run_api]
}

# IAM policy enabling unauthenticated (public) access
data "google_iam_policy" "noauth" {
  binding {
    role = "roles/run.invoker"
    members = [
      "allUsers",
    ]
  }
}

# Apply the IAM policy to the Cloud Run Service
resource "google_cloud_run_service_iam_policy" "noauth" {
  location    = google_cloud_run_service.app.location
  project     = google_cloud_run_service.app.project
  service     = google_cloud_run_service.app.name
  policy_data = data.google_iam_policy.noauth.policy_data
}
```

2. Run apply to deploy the application:
```bash
terraform apply
```
Type `yes` and wait for the Cloud Run service to deploy.
</details>

---

### Task 17: Locate the Address of the Deployed Service
Now that you’ve deployed the web service, it’s time to locate the running application. To achieve that, add an output block to the `output.tf` file to receive the URL of the deployed service.

<details>
<summary>💡 Hint</summary>

Define a new output in `/usercode/output.tf` named `service_url`. The value should reference `google_cloud_run_service.app.status[0].url`.
</details>

<details>
<summary>🛠️ Solution</summary>

1. Open `/usercode/output.tf` and append:
```hcl
output "service_url" {
  value       = google_cloud_run_service.app.status[0].url
  description = "The URL of the deployed Cloud Run service"
}
```

2. Run `terraform apply` or `terraform output` to output the URL:
```bash
terraform apply
```
You will see the `service_url` printed in the outputs block. Open the URL in your browser to view your Django application running live on Cloud Run.
</details>

---

### Task 18: Destroy the Resources
Using Terraform to manage infrastructure allows for repeatability and automation. It also ensures that you can remove resources cleanly when they’re no longer required, reducing infrastructure costs and maintaining good resource hygiene. Destroying resources is useful when you want to decommission or delete all the resources defined in your Terraform configuration files and return your environment to its previous state or to clean up resources that are no longer needed.

To complete this task, perform the following operations:
1. Delete the Kubernetes cluster.
2. Destroy the Terraform infrastructure created in this project.
3. Delete the Google Cloud project.

<details>
<summary>💡 Hint</summary>

Use `terraform destroy` to tear down all resources managed by Terraform in `/usercode`. Then, delete the GCP project using the `gcloud projects delete` command to ensure no orphan billing resources remain.
</details>

<details>
<summary>🛠️ Solution</summary>

Run the following commands in your terminal:
```bash
# 1 & 2. Destroy all resources defined in your Terraform config (GKE Cluster, Node Pool, Storage Bucket, Artifact Registry, etc.)
terraform destroy

# 3. Delete the entire Google Cloud project using the CLI
gcloud projects delete my-terraform-gcp-project
```
Confirm both actions by typing `yes` when prompted.
</details>
