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

variable "app_domain" {
  description = "Public HTTPS DNS hostname for UniCircle (bare hostname, no scheme or wildcard) for S3 CORS AllowedOrigins."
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
