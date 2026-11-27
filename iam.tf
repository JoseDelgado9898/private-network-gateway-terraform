locals {
  # Databricks' AWS account role that assumes the cross-account role to manage gateway ENIs.
  databricks_png_principal_arn = "arn:aws:iam::414351767826:role/png-management-role"

  aws_account_id = data.aws_caller_identity.current.account_id
  region         = var.aws_region
}

data "aws_iam_policy_document" "trust" {
  statement {
    sid     = "AllowDatabricksAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [local.databricks_png_principal_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "sts:ExternalId"
      values   = [var.databricks_account_id]
    }
  }
}

# Permission policy from the Databricks docs. All statements are required.
data "aws_iam_policy_document" "permissions" {
  # 1. Create the gateway ENI in the subnet and security group.
  statement {
    sid     = "CreateNicInVpc"
    effect  = "Allow"
    actions = ["ec2:CreateNetworkInterface"]
    resources = [
      "arn:aws:ec2:${local.region}:${local.aws_account_id}:network-interface/*",
      "arn:aws:ec2:${local.region}:${local.aws_account_id}:subnet/*",
      "arn:aws:ec2:${local.region}:${local.aws_account_id}:security-group/*",
    ]
  }

  # 2. Manage and clean up the ENI.
  statement {
    sid       = "ManageAndCleanupNic"
    effect    = "Allow"
    actions   = ["ec2:CreateNetworkInterfacePermission", "ec2:DeleteNetworkInterface", "ec2:CreateTags"]
    resources = ["arn:aws:ec2:${local.region}:${local.aws_account_id}:network-interface/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.region]
    }
  }

  # 3. Create the resource gateway, only in the approved VPC and only when tagged as Databricks.
  statement {
    sid       = "CreateGatewayInVpcOnly"
    effect    = "Allow"
    actions   = ["vpc-lattice:CreateResourceGateway"]
    resources = ["arn:aws:vpc-lattice:${local.region}:${local.aws_account_id}:resourcegateway/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.region]
    }
    condition {
      test     = "StringEquals"
      variable = "vpc-lattice:VpcId"
      values   = [var.vpc_id]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Vendor"
      values   = ["Databricks"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/DatabricksGateway"
      values   = ["true"]
    }
  }

  # 4. Create managed resource configurations.
  statement {
    sid       = "CreateManagedGatewayResources"
    effect    = "Allow"
    actions   = ["vpc-lattice:CreateResourceConfiguration"]
    resources = ["arn:aws:vpc-lattice:${local.region}:${local.aws_account_id}:resourceconfiguration/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.region]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Vendor"
      values   = ["Databricks"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/DatabricksManaged"
      values   = ["true"]
    }
  }

  # 5. Create resource configurations only on Databricks-created gateways.
  statement {
    sid       = "CreateConfigOnDatabricksGatewayOnly"
    effect    = "Allow"
    actions   = ["vpc-lattice:CreateResourceConfiguration"]
    resources = ["arn:aws:vpc-lattice:${local.region}:${local.aws_account_id}:resourcegateway/*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.region]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Vendor"
      values   = ["Databricks"]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/DatabricksGateway"
      values   = ["true"]
    }
  }

  # 6. Deny resource configurations that carry the DatabricksGateway tag.
  statement {
    sid       = "DenyGatewayTagOnConfig"
    effect    = "Deny"
    actions   = ["vpc-lattice:CreateResourceConfiguration"]
    resources = ["*"]

    condition {
      test     = "Null"
      variable = "aws:RequestTag/DatabricksGateway"
      values   = ["false"]
    }
  }

  # 7. Tag resources only on create.
  statement {
    sid     = "TagOnCreateOnly"
    effect  = "Allow"
    actions = ["vpc-lattice:TagResource"]
    resources = [
      "arn:aws:vpc-lattice:${local.region}:${local.aws_account_id}:resourcegateway/*",
      "arn:aws:vpc-lattice:${local.region}:${local.aws_account_id}:resourceconfiguration/*",
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.region]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:RequestTag/Vendor"
      values   = ["Databricks"]
    }
    condition {
      test     = "StringEquals"
      variable = "vpc-lattice:CreateAction"
      values   = ["CreateResourceGateway", "CreateResourceConfiguration"]
    }
  }

  # 8. Read and delete Databricks-managed gateway resources.
  statement {
    sid    = "ManageManagedGatewayResources"
    effect = "Allow"
    actions = [
      "vpc-lattice:GetResourceGateway",
      "vpc-lattice:DeleteResourceGateway",
      "vpc-lattice:GetResourceConfiguration",
      "vpc-lattice:DeleteResourceConfiguration",
      "vpc-lattice:PutResourcePolicy",
      "vpc-lattice:DeleteResourcePolicy",
    ]
    resources = [
      "arn:aws:vpc-lattice:${local.region}:${local.aws_account_id}:resourcegateway/*",
      "arn:aws:vpc-lattice:${local.region}:${local.aws_account_id}:resourceconfiguration/*",
    ]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.region]
    }
    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/Vendor"
      values   = ["Databricks"]
    }
  }

  # 9. List and describe networking resources in the region.
  statement {
    sid    = "ListAndDescribeInRegion"
    effect = "Allow"
    actions = [
      "vpc-lattice:GetResourcePolicy",
      "vpc-lattice:ListResourceGateways",
      "vpc-lattice:ListResourceConfigurations",
      "ec2:DescribeNetworkInterfaces",
      "ec2:DescribeVpcs",
      "ec2:DescribeSubnets",
      "ec2:DescribeSecurityGroups",
      "ec2:DescribeAvailabilityZones",
      "ec2:DescribeRouteTables",
    ]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [local.region]
    }
  }

  # 10. Allow creation of the VPC Lattice service-linked role if it doesn't exist.
  statement {
    sid       = "VpcLatticeServiceLinkedRole"
    effect    = "Allow"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["arn:aws:iam::${local.aws_account_id}:role/aws-service-role/vpc-lattice.amazonaws.com/AWSServiceRoleForVpcLattice"]

    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values   = ["vpc-lattice.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "png" {
  name               = var.iam_role_name
  description        = "Cross-account role Databricks assumes to manage the private network gateway ENI"
  assume_role_policy = data.aws_iam_policy_document.trust.json
}

resource "aws_iam_role_policy" "png" {
  name   = "${var.name_prefix}-png-permissions"
  role   = aws_iam_role.png.id
  policy = data.aws_iam_policy_document.permissions.json
}
