# ==============================================================================
# Compute module — mirrors infra/ec2/provision_ec2.sh
# Public App EC2 + optional private DB EC2 (enable_private_db_ec2 toggles the
# single-EC2 fallback). Attaches the pre-provisioned LabInstanceProfile only;
# zero aws_iam_* resources. IMDSv2 required, T3 Unlimited disabled.
# ==============================================================================

# The App host is intentionally Internet-facing (R1 reachable endpoint). Its
# ephemeral public IPv4 is reviewed as safe: exposure is limited by
# unicircle-sg-app (80/443 + operator /32 SSH only). The DB host has none.
resource "aws_instance" "app" {
  ami                         = var.ami_id
  instance_type               = var.app_instance_type
  key_name                    = var.key_name
  subnet_id                   = var.public_subnet_id
  vpc_security_group_ids      = [var.sg_app_id]
  associate_public_ip_address = true # NOSONAR(terraform:S6329) intentional public App endpoint (R1)
  iam_instance_profile        = var.iam_instance_profile

  credit_specification {
    cpu_credits = "standard"
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size           = var.root_volume_size_gb
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true

    tags = {
      Name = "unicircle-app-root"
      Role = "app"
    }
  }

  tags = {
    Name = "unicircle-app-ec2"
    Role = "app"
  }

  lifecycle {
    # A newer AL2023 AMI in SSM must not force-replace a running host.
    ignore_changes = [ami]
  }
}

resource "aws_instance" "db" {
  count = var.enable_private_db_ec2 ? 1 : 0

  ami                         = var.db_custom_ami_id != "" ? var.db_custom_ami_id : var.ami_id
  instance_type               = var.db_instance_type
  key_name                    = var.key_name
  subnet_id                   = var.private_subnet_id
  vpc_security_group_ids      = [var.sg_db_id]
  associate_public_ip_address = false
  iam_instance_profile        = var.attach_db_instance_profile ? var.iam_instance_profile : null

  credit_specification {
    cpu_credits = "standard"
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size           = var.root_volume_size_gb
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true

    tags = {
      Name = "unicircle-db-root"
      Role = "db"
    }
  }

  tags = {
    Name = "unicircle-db-ec2"
    Role = "db"
  }

  lifecycle {
    ignore_changes = [ami]
  }
}
