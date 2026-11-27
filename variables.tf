variable "databricks_account_id" {
  description = "Databricks account ID. Also used as the sts:ExternalId in the cross-account trust policy."
  type        = string
}

variable "aws_region" {
  description = "AWS region for the gateway subnet, security group, and IAM resources. Must match the NCC region."
  type        = string
}

variable "vpc_id" {
  description = "Existing VPC that contains the gateway subnet."
  type        = string
}

variable "gateway_subnet_cidr" {
  description = "CIDR for the dedicated gateway subnet, for example 10.0.1.0/28. Must be a /28 or larger block."
  type        = string
  default     = "10.0.1.0/28"

  validation {
    condition     = can(cidrhost(var.gateway_subnet_cidr, 0)) && tonumber(split("/", var.gateway_subnet_cidr)[1]) <= 28
    error_message = "gateway_subnet_cidr must be a valid IPv4 CIDR with a prefix of /28 or larger (for example 10.0.1.0/28)."
  }
}

variable "availability_zone" {
  description = "AZ name for the gateway subnet (for example us-east-1a). Private Preview supports exactly one AZ, and only certain physical AZs. AZ names map to physical zones per AWS account, so confirm this name maps to a supported zone."
  type        = string
}

variable "destinations" {
  description = "DNS names to route through the gateway. At least one is required."
  type        = list(string)
  default     = []
}

variable "name_prefix" {
  description = "Prefix for AWS and Databricks resource names."
  type        = string
  default     = "png"
}

variable "iam_role_name" {
  description = "Name of the cross-account IAM role Databricks assumes (1-64 characters)."
  type        = string

  validation {
    condition     = can(regex("^[\\w+=,.@-]{1,64}$", var.iam_role_name))
    error_message = "iam_role_name must be 1-64 characters: letters, numbers, and + = , . @ _ -."
  }
}

variable "gateway_name" {
  description = "Display name of the private network gateway."
  type        = string
}

variable "subnet_name" {
  description = "Name of the gateway subnet, shown as its Name tag in AWS."
  type        = string
}

variable "route_table_id" {
  description = "Optional route table to associate with the gateway subnet. Null leaves the subnet on the VPC main route table."
  type        = string
  default     = null
}

variable "create_ncc" {
  description = "true creates an NCC named ncc_name. false looks up an existing NCC with that name."
  type        = bool
  default     = false
}

variable "ncc_name" {
  description = "Name of the NCC. Created when create_ncc is true, otherwise must already exist in the account."
  type        = string
  default     = null
}

variable "workspace_ids" {
  description = "Workspace IDs to attach to the NCC. A workspace can only have one NCC, so this overwrites any existing binding."
  type        = list(string)
  default     = []
}
