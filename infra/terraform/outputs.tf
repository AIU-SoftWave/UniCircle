# Public IPv4 values are ephemeral (change on every Learner Lab stop/start).
# Read them from outputs — never hardcode them. Run `terraform apply -refresh-only`
# after `infra/ec2/manage_instances.sh start` to refresh.

output "aws_region" {
  description = "Deployment region."
  value       = var.aws_region
}

output "deploy_mode" {
  description = "2-ec2 or single-ec2 (mirrors DEPLOY_MODE in infra/config.env)."
  value       = var.enable_private_db_ec2 ? "2-ec2" : "single-ec2"
}

output "vpc_id" {
  description = "unicircle-vpc ID."
  value       = module.network.vpc_id
}

output "public_subnet_id" {
  description = "unicircle-public-subnet ID."
  value       = module.network.public_subnet_id
}

output "private_subnet_id" {
  description = "unicircle-private-subnet ID."
  value       = module.network.private_subnet_id
}

output "vpce_s3_id" {
  description = "S3 Gateway VPC Endpoint ID (null when disabled)."
  value       = module.network.vpce_s3_id
}

output "sg_app_id" {
  description = "unicircle-sg-app ID."
  value       = module.network.sg_app_id
}

output "sg_db_id" {
  description = "unicircle-sg-db ID."
  value       = module.network.sg_db_id
}

output "ami_id" {
  description = "Amazon Linux 2023 AMI resolved from SSM at plan time."
  value       = nonsensitive(data.aws_ssm_parameter.al2023_ami.value)
}

output "app_instance_id" {
  description = "unicircle-app-ec2 instance ID."
  value       = module.compute.app_instance_id
}

output "app_public_ip" {
  description = "Current (ephemeral) public IPv4 of unicircle-app-ec2."
  value       = module.compute.app_public_ip
}

output "app_private_ip" {
  description = "Private IPv4 of unicircle-app-ec2."
  value       = module.compute.app_private_ip
}

output "db_instance_id" {
  description = "unicircle-db-ec2 instance ID (null in single-EC2 mode)."
  value       = module.compute.db_instance_id
}

output "db_private_ip" {
  description = "Private IPv4 of unicircle-db-ec2 (null in single-EC2 mode). Use as DB_PRIVATE_IP / --db-ip."
  value       = module.compute.db_private_ip
}

output "ebs_data_volume_id" {
  description = "Dedicated EBS data volume ID (pass to infra/storage/mount_data_volume.sh)."
  value       = module.storage.ebs_data_volume_id
}

output "ebs_data_az" {
  description = "Availability Zone of the EBS data volume."
  value       = module.storage.ebs_data_az
}

output "s3_bucket_name" {
  description = "Private versioned S3 bucket name."
  value       = module.storage.s3_bucket_name
}

output "s3_bucket_arn" {
  description = "Private versioned S3 bucket ARN."
  value       = module.storage.s3_bucket_arn
}

output "s3_cors_allowed_origin" {
  description = "HTTPS origin allowed by the S3 bucket CORS rule for browser presigned uploads."
  value       = module.storage.s3_cors_allowed_origin
}
