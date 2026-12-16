terraform {
  required_version = ">= 1.6.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # ADR-003: local, gitignored state only (no S3/DynamoDB backend in Learner Lab).
  # Never commit terraform.tfstate* — it is plaintext JSON with resource IDs.
}
