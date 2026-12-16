# ------------------------------------------------------------------------------
# Region & placement (AWS Academy Learner Lab guardrails)
# ------------------------------------------------------------------------------
variable "aws_region" {
  description = "AWS region. Learner Lab allows only us-east-1 or us-west-2."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = contains(["us-east-1", "us-west-2"], var.aws_region)
    error_message = "aws_region must be us-east-1 or us-west-2 (AWS Academy Learner Lab guardrail)."
  }
}

variable "availability_zone" {
  description = "Single AZ for both subnets, both EC2 hosts and the EBS data volume (zero cross-AZ cost, EBS affinity)."
  type        = string
  default     = "us-east-1a"
}

variable "project_tag" {
  description = "Project tag applied to every resource via provider default_tags."
  type        = string
  default     = "CSE363"
}

# ------------------------------------------------------------------------------
# Network (aligned with docs/03-architecture/VPC_NETWORKING.md)
# ------------------------------------------------------------------------------
variable "vpc_cidr" {
  description = "CIDR block for unicircle-vpc."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for unicircle-public-subnet."
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR block for unicircle-private-subnet (local-only route table, no IGW/NAT)."
  type        = string
  default     = "10.0.2.0/24"
}

variable "vpc_dns_ip" {
  description = "VPC Route 53 Resolver address as a /32 (VPC base + 2)."
  type        = string
  default     = "10.0.0.2/32"
}

variable "enable_s3_vpce" {
  description = "Create the $0/hr S3 Gateway VPC Endpoint on the private route table."
  type        = bool
  default     = true
}

variable "operator_cidr" {
  description = "Operator public IPv4 as a single-host /32 for SSH to unicircle-sg-app. Refresh after every 4-hour lab reset."
  type        = string

  validation {
    condition     = can(regex("^([0-9]{1,3}\\.){3}[0-9]{1,3}/32$", var.operator_cidr)) && var.operator_cidr != "0.0.0.0/32"
    error_message = "operator_cidr must be a single-host /32 CIDR (never 0.0.0.0/0)."
  }
}

variable "db_port" {
  description = "Database port allowed only sg-app -> sg-db (SG-to-SG). Never exposed publicly."
  type        = number
  default     = 5432

  validation {
    condition     = var.db_port > 0 && var.db_port < 65536
    error_message = "db_port must be a valid TCP port."
  }
}

# ------------------------------------------------------------------------------
# Compute (aligned with ADR-000 / ADR-001)
# ------------------------------------------------------------------------------
variable "enable_private_db_ec2" {
  description = "true = 2-EC2 topology (public App + private DB). false = single-EC2 Core fallback (DB container on the App host)."
  type        = bool
  default     = true
}

variable "key_name" {
  description = "Name of an EXISTING EC2 key pair in the region (never commit the .pem)."
  type        = string
}

variable "iam_instance_profile" {
  description = "Pre-provisioned Learner Lab instance profile. Terraform never creates IAM resources."
  type        = string
  default     = "LabInstanceProfile"
}

variable "app_instance_type" {
  description = "Instance type for unicircle-app-ec2."
  type        = string
  default     = "t3.small"

  validation {
    condition     = contains(["t2.micro", "t3.micro", "t3.small"], var.app_instance_type)
    error_message = "app_instance_type must be a Learner Lab low-cost type: t2.micro, t3.micro or t3.small."
  }
}

variable "db_instance_type" {
  description = "Instance type for unicircle-db-ec2."
  type        = string
  default     = "t3.micro"

  validation {
    condition     = contains(["t2.micro", "t3.micro", "t3.small"], var.db_instance_type)
    error_message = "db_instance_type must be a Learner Lab low-cost type: t2.micro, t3.micro or t3.small."
  }
}

variable "root_volume_size_gb" {
  description = "Root gp3 volume size for each EC2 host."
  type        = number
  default     = 8
}

variable "db_custom_ami_id" {
  description = "Optional pre-built Golden AMI for the private DB host. Empty = latest Amazon Linux 2023 from SSM."
  type        = string
  default     = ""
}

# ------------------------------------------------------------------------------
# Storage (R4 EBS + R5 S3)
# ------------------------------------------------------------------------------
variable "ebs_data_size_gb" {
  description = "Size of the dedicated EBS data volume mounted at /mnt/db-data."
  type        = number
  default     = 10
}

variable "ebs_data_type" {
  description = "EBS data volume type."
  type        = string
  default     = "gp3"
}

variable "ebs_data_device" {
  description = "Device name used to attach the EBS data volume."
  type        = string
  default     = "/dev/sdf"
}

variable "s3_bucket_name" {
  description = "Optional explicit bucket name. Empty = unicircle-cse363-<account-id>-<region> (same convention as the CLI scripts)."
  type        = string
  default     = ""
}

variable "s3_force_destroy" {
  description = "Delete all object versions on terraform destroy (R8 clean teardown). Synthetic test data only."
  type        = bool
  default     = true
}

variable "app_domain" {
  description = "Public HTTPS DNS hostname for UniCircle (e.g. unicircle.example.test). Used to restrict S3 CORS AllowedOrigins to https://<app_domain>."
  type        = string

  validation {
    condition = (
      length(var.app_domain) > 0 &&
      length(var.app_domain) <= 253 &&
      !strcontains(var.app_domain, "*") &&
      !startswith(lower(var.app_domain), "http://") &&
      !startswith(lower(var.app_domain), "https://") &&
      !can(regex("^([0-9]{1,3}\\.){3}[0-9]{1,3}$", var.app_domain)) &&
      can(regex("^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?(\\.[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$", var.app_domain))
    )
    error_message = "app_domain must be a bare DNS hostname (e.g. unicircle.example.test) without scheme (http:// or https://), wildcards (*), paths, or bare IPv4 addresses."
  }
}
