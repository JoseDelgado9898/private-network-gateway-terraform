locals {
  ncc_id = var.create_ncc ? one(databricks_mws_network_connectivity_config.this[*].network_connectivity_config_id) : one(data.databricks_mws_network_connectivity_config.existing[*].network_connectivity_config_id)
}

# Look up an NCC that already exists (create_ncc = false).
data "databricks_mws_network_connectivity_config" "existing" {
  provider = databricks.account
  count    = var.create_ncc ? 0 : 1

  name = var.ncc_name

  lifecycle {
    postcondition {
      condition     = self.region == var.aws_region
      error_message = "The NCC named ncc_name is in a different region than aws_region. NCCs and gateways must share a region."
    }
  }
}

# Create the NCC (create_ncc = true).
resource "databricks_mws_network_connectivity_config" "this" {
  provider = databricks.account
  count    = var.create_ncc ? 1 : 0

  name   = var.ncc_name
  region = var.aws_region
}

# IAM roles and security groups can take a moment to become visible to Databricks.
# Destroy waits longer so Databricks can remove the gateway ENI before the subnet,
# security group, and role are deleted.
resource "time_sleep" "png_buffer" {
  create_duration  = "15s"
  destroy_duration = "120s"

  triggers = {
    subnet_id      = aws_subnet.gateway.id
    security_group = aws_security_group.gateway.id
    role_policy    = aws_iam_role_policy.png.id
  }
}

resource "databricks_private_network_gateway" "this" {
  provider = databricks.account

  parent       = "accounts/${var.databricks_account_id}/network-connectivity-configs/${local.ncc_id}"
  display_name = var.gateway_name
  traffic_mode = "SPECIFIC_DESTINATIONS"

  aws_cloud_connection = {
    cross_account_role = {
      role_arn = aws_iam_role.png.arn
    }
    gateway_subnets = [{
      subnet_id = aws_subnet.gateway.id
    }]
    security_group_ids = [aws_security_group.gateway.id]
  }

  # Amazon-provided DNS is used when private_dns_resolvers is omitted.
  destinations = [for d in var.destinations : {
    destination_type = "DNS_NAME"
    value            = d
  }]

  depends_on = [time_sleep.png_buffer]

  lifecycle {
    precondition {
      condition     = length(var.destinations) > 0
      error_message = "At least one destination is required."
    }
  }
}

resource "databricks_mws_ncc_binding" "this" {
  provider = databricks.account
  for_each = toset(var.workspace_ids)

  network_connectivity_config_id = local.ncc_id
  workspace_id                   = each.value

  depends_on = [databricks_private_network_gateway.this]
}
