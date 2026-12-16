output "ebs_data_volume_id" {
  description = "EBS data volume ID."
  value       = aws_ebs_volume.data.id
}

output "ebs_data_az" {
  description = "EBS data volume AZ."
  value       = aws_ebs_volume.data.availability_zone
}

output "s3_bucket_name" {
  description = "S3 bucket name."
  value       = terraform_data.bucket.input.bucket
}

output "s3_bucket_arn" {
  description = "S3 bucket ARN."
  value       = local.bucket_arn
}

output "s3_cors_allowed_origin" {
  description = "HTTPS origin allowed by the S3 bucket CORS rule."
  value       = one(one(aws_s3_bucket_cors_configuration.this.cors_rule).allowed_origins)
}
