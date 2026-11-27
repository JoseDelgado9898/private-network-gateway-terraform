# AWS Private Network Gateway (Terraform)

Builds everything needed for a Databricks private network gateway (Private Preview) on AWS:

- Dedicated gateway subnet (in an existing VPC) and a security group (no inbound, all outbound)
- Cross-account IAM role and permission policy, created from scratch
- NCC, looked up by name (default) or created with `create_ncc = true`
- `databricks_private_network_gateway`
- Workspace attachment to the NCC

## Prerequisites

- Terraform >= 1.5 and AWS CLI credentials with permission to manage VPC subnets, security groups, and IAM roles.
- A Databricks account admin service principal with an OAuth secret.
- Private Preview access for your account, in the target region and AZ. Your Databricks account team confirms this.
- Serverless compute enabled on the target workspace(s).
- DNS for your private resources is resolvable through Amazon-provided DNS. Associate any Route 53 private hosted zones with the VPC.

## Usage

```bash
export DATABRICKS_CLIENT_ID="<service-principal-client-id>"
export DATABRICKS_CLIENT_SECRET="<service-principal-oauth-secret>"
export AWS_PROFILE="<your-aws-profile>"   # or set AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY

cp terraform.tfvars.example terraform.tfvars   # fill in values (gitignored)

terraform init
terraform plan
terraform apply
```

Wait for `gateway_state` to be `ESTABLISHED`. The gateway resource polls the create operation itself.

## Things to know

- **Replacement:** changing `subnet`, `security group`, or the IAM role forces the gateway to be replaced. Only `display_name` and `destinations` update in place.
- **Destroy order:** the gateway is destroyed first. `time_sleep.png_buffer` then waits 120s so Databricks can remove the gateway network interface before the subnet, security group, and role are deleted.
- **Destinations:** the gateway always uses `SPECIFIC_DESTINATIONS`, so `destinations` must contain at least one DNS name. A `precondition` enforces this.
- **Workspace binding:** a workspace can have only one NCC, so binding overwrites any existing NCC attachment.
- **IPv6:** gateway traffic is IPv6 only. The security group allows IPv6 egress. Whether the subnet needs an IPv6 CIDR is not confirmed yet.
- **Trusted principal:** the Databricks role `arn:aws:iam::414351767826:role/png-management-role` is hardcoded in `iam.tf`.
- **Lock file:** commit `.terraform.lock.hcl` so provider versions stay pinned.

## Not included

This module stops at the gateway, its subnet and security group, the IAM role, the NCC, and workspace bindings. The customer is responsible for:

- VPC peering and Transit Gateway attachments
- VPN and Direct Connect to on-prem networks
- Routes to the destinations in the gateway subnet's route table
- Route 53 private hosted zones and resolver rules
- On-prem DNS resolution

## Files

| File | Purpose |
| --- | --- |
| `versions.tf` | Provider requirements |
| `providers.tf` | AWS and Databricks account providers |
| `variables.tf` | Inputs and validations |
| `network.tf` | Subnet, route table association, security group |
| `iam.tf` | Trust policy, permission policy, IAM role |
| `gateway.tf` | NCC, propagation buffer, gateway, workspace bindings |
| `outputs.tf` | Outputs |
