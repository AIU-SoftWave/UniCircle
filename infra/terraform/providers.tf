provider "aws" {
  region = var.aws_region

  # Every taggable resource is discoverable by infra/verify_milestone_b.sh
  # (Project=CSE363) and distinguishable from CLI-managed stacks (ManagedBy).
  default_tags {
    tags = {
      Project   = var.project_tag
      ManagedBy = "terraform"
    }
  }
}
