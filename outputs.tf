output "ncc_id" {
  description = "NCC ID used by the gateway (created or looked up by name)."
  value       = local.ncc_id
}

output "gateway_name" {
  description = "Canonical resource name of the gateway."
  value       = databricks_private_network_gateway.this.name
}

output "gateway_id" {
  description = "Gateway ID (last segment of gateway_name)."
  value       = element(split("/", databricks_private_network_gateway.this.name), length(split("/", databricks_private_network_gateway.this.name)) - 1)
}

output "gateway_state" {
  description = "Gateway lifecycle state (ESTABLISHED when ready)."
  value       = databricks_private_network_gateway.this.state
}

output "gateway_error_message" {
  description = "Failure reason when the gateway is FAILED."
  value       = databricks_private_network_gateway.this.error_message
}

output "cross_account_role_arn" {
  description = "ARN of the cross-account IAM role created for Databricks."
  value       = aws_iam_role.png.arn
}

output "gateway_subnet_id" {
  description = "ID of the dedicated gateway subnet."
  value       = aws_subnet.gateway.id
}


output "security_group_id" {
  description = "ID of the gateway security group."
  value       = aws_security_group.gateway.id
}

output "bound_workspace_ids" {
  description = "Workspaces attached to the NCC."
  value       = [for k, _ in databricks_mws_ncc_binding.this : k]
}
