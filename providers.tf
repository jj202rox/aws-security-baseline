provider "aws" {
  region  = var.region
  profile = var.aws_profile

  default_tags {
    tags = {
      Project    = var.project
      ManagedBy  = "terraform"
      Repository = "aws-security-baseline"
    }
  }
}

