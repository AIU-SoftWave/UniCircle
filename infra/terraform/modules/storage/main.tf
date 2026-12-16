# ==============================================================================
# Storage module — mirrors infra/storage/provision_storage.sh
# Dedicated encrypted gp3 EBS data volume (mounted at /mnt/db-data by
# infra/storage/mount_data_volume.sh) + private versioned SSE-S3 bucket.
# ==============================================================================

resource "aws_ebs_volume" "data" {
  availability_zone = var.target_az
  size              = var.ebs_data_size_gb
  type              = var.ebs_data_type
  encrypted         = true

  tags = {
    Name = "unicircle-db-data"
    Role = "storage"
  }
}

resource "aws_volume_attachment" "data" {
  device_name = var.ebs_data_device
  volume_id   = aws_ebs_volume.data.id
  instance_id = var.target_instance_id

  # Stop the host before detaching on destroy so the filesystem is not torn.
  stop_instance_before_detaching = true
}

data "aws_partition" "current" {}

locals {
  bucket_arn = "arn:${data.aws_partition.current.partition}:s3:::${var.s3_bucket_name}"
}

# Learner Lab's SCP denies s3:GetBucketObjectLockConfiguration, which the
# hashicorp/aws `aws_s3_bucket` resource always reads (AccessDenied -> apply
# fails). So only the bucket container is created/deleted via AWS CLI v2; all
# security settings below remain declarative Terraform resources.
#
# Server access logging is intentionally off: it needs a second bucket (extra
# cost and another resource to clean up in Learner Lab). CloudTrail management
# events cover bucket-level auditing for this course project.
resource "terraform_data" "bucket" {
  input = {
    bucket        = var.s3_bucket_name
    region        = var.aws_region
    force_destroy = var.s3_force_destroy
    script        = "${path.module}/scripts/s3_bucket.sh"
  }

  provisioner "local-exec" {
    command = "bash \"${self.input.script}\" create \"${self.input.bucket}\" \"${self.input.region}\""
  }

  # R8: empties all versions + delete markers (like force_destroy) then deletes.
  provisioner "local-exec" {
    when    = destroy
    command = "bash \"${self.input.script}\" destroy \"${self.input.bucket}\" \"${self.input.region}\" \"${self.input.force_destroy}\""
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = terraform_data.bucket.input.bucket

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "this" {
  bucket = terraform_data.bucket.input.bucket

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = terraform_data.bucket.input.bucket

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = terraform_data.bucket.input.bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Deny any request not made over TLS (aws:SecureTransport = false).
# Inline JSON keeps this module free of any aws_iam_* blocks.
resource "aws_s3_bucket_policy" "tls_only" {
  bucket = terraform_data.bucket.input.bucket

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "DenyInsecureTransport"
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [local.bucket_arn, "${local.bucket_arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })

  # Apply after Block Public Access so the policy is evaluated with BPA ON.
  depends_on = [aws_s3_bucket_public_access_block.this]
}

# Allow browser presigned POST uploads and presigned GET downloads strictly
# from https://<app_domain> (SRS §4.2, Issue #90). Never allow wildcard origins.
resource "aws_s3_bucket_cors_configuration" "this" {
  bucket = terraform_data.bucket.input.bucket

  cors_rule {
    id = "unicircle-browser-presigned-uploads"
    allowed_headers = [
      "Content-Type",
      "Content-Length",
      "Content-MD5",
      "x-amz-date",
      "x-amz-security-token",
      "x-amz-content-sha256",
    ]
    allowed_methods = ["GET", "POST"]
    allowed_origins = ["https://${var.app_domain}"]
    expose_headers  = ["ETag", "x-amz-version-id"]
    max_age_seconds = 3600
  }
}
