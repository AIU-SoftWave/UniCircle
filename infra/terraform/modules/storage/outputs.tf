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
  value       = aws_s3_bucket.this.bucket
}

output "s3_bucket_arn" {
  description = "S3 bucket ARN."
  value       = aws_s3_bucket.this.arn
}
