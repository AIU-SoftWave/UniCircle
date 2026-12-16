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

resource "aws_s3_bucket" "this" {
  bucket = var.s3_bucket_name

  # R8: lets `terraform destroy` remove all versions + delete markers without
  # Lambda custom resources or new IAM roles (blocked in Learner Lab).
  force_destroy = var.s3_force_destroy

  tags = {
    Name = var.s3_bucket_name
    Role = "storage"
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}
