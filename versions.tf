terraform {
  required_version = ">= 1.10.0" # S3 native state locking (use_lockfile)

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }

  # Partial configuration: bucket and profile come from backend.hcl (not committed).
  # terraform init -backend-config=backend.hcl
  backend "s3" {
    key          = "aws-security-baseline/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
