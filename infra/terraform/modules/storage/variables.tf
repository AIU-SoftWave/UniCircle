variable "aws_region" {
  description = "Region for the S3 bucket (passed to the AWS CLI helper)."
  type        = string
}

variable "target_instance_id" {
  description = "Database-bearing EC2 instance that receives the data volume."
  type        = string
}

variable "target_az" {
  description = "AZ of the target instance (EBS volumes are AZ-scoped)."
  type        = string
}

variable "ebs_data_size_gb" {
  description = "EBS data volume size (GiB)."
  type        = number
}

variable "ebs_data_type" {
  description = "EBS data volume type."
  type        = string
}

variable "ebs_data_device" {
  description = "Attachment device name."
  type        = string
}

variable "s3_bucket_name" {
  description = "Globally unique S3 bucket name."
  type        = string
}

variable "s3_force_destroy" {
  description = "Let terraform destroy delete all object versions before deleting the bucket."
  type        = bool
}
