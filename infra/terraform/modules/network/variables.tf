variable "aws_region" {
  description = "AWS region (used to resolve the S3 service/prefix list)."
  type        = string
}

variable "availability_zone" {
  description = "AZ for both subnets."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR."
  type        = string
}

variable "public_subnet_cidr" {
  description = "Public subnet CIDR."
  type        = string
}

variable "private_subnet_cidr" {
  description = "Private subnet CIDR."
  type        = string
}

variable "vpc_dns_ip" {
  description = "VPC Route 53 Resolver /32."
  type        = string
}

variable "enable_s3_vpce" {
  description = "Create the S3 Gateway VPC Endpoint."
  type        = bool
}

variable "operator_cidr" {
  description = "Operator /32 allowed to SSH into sg-app."
  type        = string
}

variable "db_port" {
  description = "Database port (sg-app -> sg-db only)."
  type        = number
}
