data "aws_caller_identity" "current" {}

# Dedicated subnet for the gateway network interface. Private Preview supports
# exactly one subnet in one Availability Zone.
resource "aws_subnet" "gateway" {
  vpc_id                  = var.vpc_id
  cidr_block              = var.gateway_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name = var.subnet_name
  }
}

resource "aws_route_table_association" "gateway" {
  count = var.route_table_id == null ? 0 : 1

  subnet_id      = aws_subnet.gateway.id
  route_table_id = var.route_table_id
}

# No inbound rules. Terraform removes the default allow-all egress rule on
# create, so all-outbound is declared explicitly below (IPv4 and IPv6).
resource "aws_security_group" "gateway" {
  name_prefix = "${var.name_prefix}-gateway-"
  description = "Private network gateway ENI: no inbound, all outbound"
  vpc_id      = var.vpc_id

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_egress_rule" "all_ipv4" {
  security_group_id = aws_security_group.gateway.id
  description       = "All outbound IPv4"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "all_ipv6" {
  security_group_id = aws_security_group.gateway.id
  description       = "All outbound IPv6"
  ip_protocol       = "-1"
  cidr_ipv6         = "::/0"
}
