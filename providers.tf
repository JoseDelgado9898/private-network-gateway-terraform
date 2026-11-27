provider "aws" {
  region = var.aws_region
}

# Account-level provider. Authentication comes from environment variables
# (DATABRICKS_CLIENT_ID / DATABRICKS_CLIENT_SECRET), never from .tfvars.
provider "databricks" {
  alias      = "account"
  host       = "https://accounts.cloud.databricks.com"
  account_id = var.databricks_account_id
}
