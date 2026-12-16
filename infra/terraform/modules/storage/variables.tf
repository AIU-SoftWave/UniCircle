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
  description = "Allow terraform destroy to delete all object versions."
  type        = bool
}
