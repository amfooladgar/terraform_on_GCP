# Template: GCP VPC Network

A custom-mode VPC with one regional subnet (Private Google Access enabled) and two
firewall rules: internal traffic allowed within the subnet, SSH allowed only via
Identity-Aware Proxy (not the open internet).

## Use this as a starting point for

Any project that needs its own VPC rather than using the project's `default` network —
which is the recommended starting point for anything beyond a quick experiment, since the
default network's auto-created subnets and permissive firewall rules aren't meant for
production use.

## Usage

```bash
cd templates/gcp-vpc-network
terraform init
terraform apply -var="project_id=your-real-project" -var="region=us-east1"
```

Or copy this directory into your own repo and adjust `variables.tf` defaults directly.

## Inputs

| Variable | Default | Description |
| --- | --- | --- |
| `project_id` | `your-gcp-project-id` | GCP project |
| `region` | `us-east1` | Region for the subnet |
| `network_name` | `custom-vpc` | VPC name |
| `subnet_name` | `custom-subnet` | Subnet name |
| `subnet_cidr` | `10.0.0.0/24` | Subnet IP range |

## Outputs

`network_id`, `network_name`, `subnet_id`, `subnet_name`, `subnet_cidr` — feed
`network_id`/`subnet_id` into other resources (e.g. `templates/gcp-gke-full-stack`'s
`network`/`subnetwork` arguments) to attach them to this VPC instead of the default one.

## Extending

- Add a Cloud NAT + Cloud Router if resources in this subnet need outbound internet
  access without public IPs.
- Add secondary IP ranges on the subnet (`secondary_ip_range` block) if you'll run a
  VPC-native GKE cluster here — see `templates/gcp-gke-full-stack`.
