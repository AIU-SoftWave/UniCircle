variable "enable_private_db_ec2" {
  description = "Create the private DB EC2 (2-EC2 topology)."
  type        = bool
}

variable "ami_id" {
  description = "Default AMI (Amazon Linux 2023 from SSM)."
  type        = string
}

variable "db_custom_ami_id" {
  description = "Optional Golden AMI for the DB host; empty = ami_id."
  type        = string
  default     = ""
}

variable "key_name" {
  description = "Existing EC2 key pair name."
  type        = string
}

variable "iam_instance_profile" {
  description = "Existing Learner Lab instance profile (never created here)."
  type        = string
}

variable "attach_db_instance_profile" {
  description = "Attach the instance profile to the DB host (only useful when the S3 endpoint exists)."
  type        = bool
  default     = true
}

variable "app_instance_type" {
  description = "App host instance type."
  type        = string
}

variable "db_instance_type" {
  description = "DB host instance type."
  type        = string
}

variable "root_volume_size_gb" {
  description = "Root gp3 volume size."
  type        = number
}

variable "public_subnet_id" {
  description = "Public subnet for the App host."
  type        = string
}

variable "private_subnet_id" {
  description = "Private subnet for the DB host."
  type        = string
}

variable "sg_app_id" {
  description = "unicircle-sg-app ID."
  type        = string
}

variable "sg_db_id" {
  description = "unicircle-sg-db ID."
  type        = string
}
