# Offline guardrail tests (no AWS credentials needed): `terraform test`
# Uses a mocked AWS provider, so they check configuration logic only —
# they are NOT evidence of a live Learner Lab apply.

mock_provider "aws" {
  # Make mocked computed values known at plan time. Runs stay in plan mode so
  # the S3 local-exec provisioner (real AWS CLI) never executes in tests.
  override_during = plan

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "000000000000"
    }
  }

  mock_data "aws_ssm_parameter" {
    defaults = {
      value = "ami-00000000000000000"
    }
  }

  mock_data "aws_ec2_managed_prefix_list" {
    defaults = {
      id = "pl-00000000"
    }
  }

  mock_resource "aws_instance" {
    defaults = {
      id                = "i-00000000000000000"
      availability_zone = "us-east-1a"
    }
  }
}

variables {
  key_name      = "example-key"
  operator_cidr = "203.0.113.10/32"
  app_domain    = "unicircle.example.test"
}

run "two_ec2_topology" {
  command = plan

  assert {
    condition     = length(module.compute.db_instance_id[*]) == 1
    error_message = "2-EC2 mode must plan the private DB EC2."
  }

  assert {
    condition     = output.deploy_mode == "2-ec2"
    error_message = "deploy_mode output should be 2-ec2."
  }

  assert {
    condition     = output.s3_bucket_name == "unicircle-cse363-000000000000-us-east-1"
    error_message = "Bucket name must follow the CLI naming convention."
  }

  assert {
    condition     = output.s3_cors_allowed_origin == "https://unicircle.example.test"
    error_message = "S3 CORS AllowedOrigins must be restricted to https://<app_domain>."
  }
}

run "single_ec2_fallback" {
  command = plan

  variables {
    enable_private_db_ec2 = false
    enable_s3_vpce        = false
  }

  assert {
    condition     = output.deploy_mode == "single-ec2"
    error_message = "deploy_mode output should be single-ec2."
  }

  assert {
    condition     = output.db_instance_id == null && output.vpce_s3_id == null
    error_message = "Single-EC2 fallback must not plan a DB EC2 or S3 endpoint."
  }
}

run "rejects_disallowed_region" {
  command = plan

  variables {
    aws_region        = "eu-west-1"
    availability_zone = "eu-west-1a"
  }

  expect_failures = [var.aws_region]
}

run "rejects_open_ssh_cidr" {
  command = plan

  variables {
    operator_cidr = "0.0.0.0/0"
  }

  expect_failures = [var.operator_cidr]
}

run "rejects_non_learner_lab_instance_type" {
  command = plan

  variables {
    app_instance_type = "m5.large"
  }

  expect_failures = [var.app_instance_type]
}

run "rejects_empty_app_domain" {
  command = plan

  variables {
    app_domain = ""
  }

  expect_failures = [var.app_domain]
}

run "rejects_wildcard_app_domain" {
  command = plan

  variables {
    app_domain = "*"
  }

  expect_failures = [var.app_domain]
}

run "rejects_wildcard_subdomain_app_domain" {
  command = plan

  variables {
    app_domain = "*.example.test"
  }

  expect_failures = [var.app_domain]
}

run "rejects_bare_ipv4_app_domain" {
  command = plan

  variables {
    app_domain = "203.0.113.10"
  }

  expect_failures = [var.app_domain]
}

run "rejects_http_scheme_app_domain" {
  command = plan

  variables {
    app_domain = "http://unicircle.example.test"
  }

  expect_failures = [var.app_domain]
}

run "rejects_https_scheme_app_domain" {
  command = plan

  variables {
    app_domain = "https://unicircle.example.test"
  }

  expect_failures = [var.app_domain]
}
