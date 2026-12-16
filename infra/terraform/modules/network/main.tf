# ==============================================================================
# Network module — mirrors infra/vpc/provision_vpc.sh
# Custom VPC, IGW, public/private subnets, explicit route tables (private is
# local-only: no IGW, no NAT Gateway), optional $0/hr S3 Gateway endpoint,
# and SG-to-SG isolated security groups.
# ==============================================================================

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "unicircle-vpc"
    Role = "vpc"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "unicircle-igw"
    Role = "network"
  }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = true

  tags = {
    Name = "unicircle-public-subnet"
    Role = "network"
  }
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.this.id
  cidr_block              = var.private_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name = "unicircle-private-subnet"
    Role = "network"
  }
}

# --- Route tables -------------------------------------------------------------
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "rtb-public"
    Role = "network"
  }
}

resource "aws_route" "public_default" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Local-only: intentionally NO 0.0.0.0/0 route (no IGW, no NAT Gateway).
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "rtb-private"
    Role = "network"
  }
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# --- $0/hr S3 Gateway VPC Endpoint ----------------------------------------------
data "aws_ec2_managed_prefix_list" "s3" {
  name = "com.amazonaws.${var.aws_region}.s3"
}

resource "aws_vpc_endpoint" "s3" {
  count = var.enable_s3_vpce ? 1 : 0

  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]

  tags = {
    Name = "vpce-s3"
    Role = "network"
  }
}

# --- Security groups ------------------------------------------------------------
# AWS forbids the `sg-` prefix in group names, so name = unicircle-sg-*,
# Name tag = sg-* (matches the CLI scripts and verify_milestone_b.sh).
# Terraform removes AWS's default allow-all egress rule on creation; only the
# explicit rules below exist.
resource "aws_security_group" "app" {
  name        = "unicircle-sg-app"
  description = "UniCircle public App EC2 least-privilege Security Group"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "sg-app"
    Role = "app"
  }
}

resource "aws_security_group" "db" {
  name        = "unicircle-sg-db"
  description = "UniCircle private DB EC2 SG-to-SG isolated Security Group"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "sg-db"
    Role = "db"
  }
}

# sg-app inbound: HTTPS, HTTP redirect, operator SSH /32 only (zero DB ports).
resource "aws_vpc_security_group_ingress_rule" "app_https" {
  security_group_id = aws_security_group.app.id
  description       = "HTTPS public ingress"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "app_http" {
  security_group_id = aws_security_group.app.id
  description       = "HTTP redirect and ACME HTTP-01"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

# Rotate this by updating operator_cidr in terraform.tfvars and running
# `terraform apply` BEFORE `infra/ec2/manage_instances.sh start` (see README).
resource "aws_vpc_security_group_ingress_rule" "app_ssh_operator" {
  security_group_id = aws_security_group.app.id
  description       = "Operator SSH and bastion entry"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = var.operator_cidr
}

# sg-app outbound: explicit least-privilege rules.
resource "aws_vpc_security_group_egress_rule" "app_to_db" {
  security_group_id            = aws_security_group.app.id
  description                  = "App to Private DB"
  ip_protocol                  = "tcp"
  from_port                    = var.db_port
  to_port                      = var.db_port
  referenced_security_group_id = aws_security_group.db.id
}

resource "aws_vpc_security_group_egress_rule" "app_ssh_to_db" {
  security_group_id            = aws_security_group.app.id
  description                  = "Bastion SSH jump to Private DB"
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
  referenced_security_group_id = aws_security_group.db.id
}

resource "aws_vpc_security_group_egress_rule" "app_https_out" {
  security_group_id = aws_security_group.app.id
  description       = "AWS APIs, ACME, container registries, OS updates"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "app_dns_udp" {
  security_group_id = aws_security_group.app.id
  description       = "VPC Route 53 Resolver DNS (UDP)"
  ip_protocol       = "udp"
  from_port         = 53
  to_port           = 53
  cidr_ipv4         = var.vpc_dns_ip
}

resource "aws_vpc_security_group_egress_rule" "app_dns_tcp" {
  security_group_id = aws_security_group.app.id
  description       = "VPC Route 53 Resolver DNS (TCP)"
  ip_protocol       = "tcp"
  from_port         = 53
  to_port           = 53
  cidr_ipv4         = var.vpc_dns_ip
}

resource "aws_vpc_security_group_egress_rule" "app_ntp" {
  security_group_id = aws_security_group.app.id
  description       = "Amazon Time Sync Service (NTP)"
  ip_protocol       = "udp"
  from_port         = 123
  to_port           = 123
  cidr_ipv4         = "169.254.169.123/32"
}

# sg-db inbound: SG-to-SG from sg-app only (zero 0.0.0.0/0).
resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  security_group_id            = aws_security_group.db.id
  description                  = "DB access from sg-app only"
  ip_protocol                  = "tcp"
  from_port                    = var.db_port
  to_port                      = var.db_port
  referenced_security_group_id = aws_security_group.app.id
}

resource "aws_vpc_security_group_ingress_rule" "db_ssh_from_app" {
  security_group_id            = aws_security_group.db.id
  description                  = "Bastion SSH from sg-app only"
  ip_protocol                  = "tcp"
  from_port                    = 22
  to_port                      = 22
  referenced_security_group_id = aws_security_group.app.id
}

# sg-db outbound: S3 prefix list (via gateway endpoint) + VPC DNS only.
resource "aws_vpc_security_group_egress_rule" "db_s3" {
  security_group_id = aws_security_group.db.id
  description       = "S3 Gateway VPC Endpoint (offline pull/backups)"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  prefix_list_id    = data.aws_ec2_managed_prefix_list.s3.id
}

resource "aws_vpc_security_group_egress_rule" "db_dns_udp" {
  security_group_id = aws_security_group.db.id
  description       = "VPC Route 53 Resolver DNS (UDP) for S3 endpoint"
  ip_protocol       = "udp"
  from_port         = 53
  to_port           = 53
  cidr_ipv4         = var.vpc_dns_ip
}

resource "aws_vpc_security_group_egress_rule" "db_dns_tcp" {
  security_group_id = aws_security_group.db.id
  description       = "VPC Route 53 Resolver DNS (TCP) for S3 endpoint"
  ip_protocol       = "tcp"
  from_port         = 53
  to_port           = 53
  cidr_ipv4         = var.vpc_dns_ip
}
