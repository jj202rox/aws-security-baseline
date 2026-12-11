# Block public S3 access for every bucket in the account, present and future.
resource "aws_s3_account_public_access_block" "this" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Encrypt every new EBS volume and snapshot in this Region with the AWS-managed key (no extra cost).
resource "aws_ebs_encryption_by_default" "this" {
  enabled = true
}

# Flags resources (S3 buckets, IAM roles, KMS keys, ...) that are shared outside the account. The external-access analyzer is free.
# Optional: the new-experience free plan's SCP denies every Access Analyzer action, so this defaults to off.
resource "aws_accessanalyzer_analyzer" "this" {
  count = var.enable_access_analyzer ? 1 : 0

  analyzer_name = "${var.name_prefix}-account-analyzer"
  type          = "ACCOUNT"
}
