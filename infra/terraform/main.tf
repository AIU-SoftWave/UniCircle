# ==============================================================================
# UniCircle — AWS Academy Learner Lab infrastructure (ADR-003, Issue #36)
# Codifies the CLI-proven topology from #21 (VPC/EC2) and #22 (EBS/S3).
# Complements — never replaces — the R7 AWS CLI v2 scripts in infra/.
# ==============================================================================

data "aws_caller_identity" "current" {}

# Latest Amazon Linux 2023 x86_64 AMI (same SSM parameter as provision_ec2.sh).
data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

check "availability_zone_in_region" {
  assert {
    condition     = startswith(var.availability_zone, var.aws_region)
    error_message = "availability_zone (${var.availability_zone}) must belong to aws_region (${var.aws_region})."
  }
}

locals {
  s3_bucket_name = var.s3_bucket_name != "" ? var.s3_bucket_name : "unicircle-cse363-${data.aws_caller_identity.current.account_id}-${var.aws_region}"
}

module "network" {
  source = "./modules/network"

  aws_region          = var.aws_region
  availability_zone   = var.availability_zone
  vpc_cidr            = var.vpc_cidr
  public_subnet_cidr  = var.public_subnet_cidr
  private_subnet_cidr = var.private_subnet_cidr
  vpc_dns_ip          = var.vpc_dns_ip
  enable_s3_vpce      = var.enable_s3_vpce
  operator_cidr       = var.operator_cidr
  db_port             = var.db_port
}

module "compute" {
  source = "./modules/compute"

  enable_private_db_ec2 = var.enable_private_db_ec2
  ami_id                = nonsensitive(data.aws_ssm_parameter.al2023_ami.value)
  db_custom_ami_id      = var.db_custom_ami_id
  key_name              = var.key_name
  iam_instance_profile  = var.iam_instance_profile
  app_instance_type     = var.app_instance_type
  db_instance_type      = var.db_instance_type
  root_volume_size_gb   = var.root_volume_size_gb
  public_subnet_id      = module.network.public_subnet_id
  private_subnet_id     = module.network.private_subnet_id
  sg_app_id             = module.network.sg_app_id
  sg_db_id              = module.network.sg_db_id

  # Mirrors provision_ec2.sh: the DB host only needs LabRole when it can reach S3.
  attach_db_instance_profile = var.enable_s3_vpce
}

module "storage" {
  source = "./modules/storage"

  aws_region = var.aws_region

  # DB-bearing host: private DB EC2 in 2-EC2 mode, App EC2 in single-EC2 fallback.
  target_instance_id = module.compute.db_bearing_instance_id
  target_az          = module.compute.db_bearing_instance_az
  ebs_data_size_gb   = var.ebs_data_size_gb
  ebs_data_type      = var.ebs_data_type
  ebs_data_device    = var.ebs_data_device
  s3_bucket_name     = local.s3_bucket_name
  s3_force_destroy   = var.s3_force_destroy
  app_domain         = var.app_domain
}
