data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition
}

module "audit_logging" {
  source = "./modules/audit-logging"

  name_prefix        = var.project
  account_id         = local.account_id
  region             = var.region
  partition          = local.partition
  log_retention_days = var.log_retention_days
  force_destroy      = var.force_destroy_buckets
}

module "account_guardrails" {
  source = "./modules/account-guardrails"

  name_prefix            = var.project
  enable_access_analyzer = var.enable_access_analyzer
}

module "security_alerts" {
  source = "./modules/security-alerts"

  name_prefix = var.project
  account_id  = local.account_id
  region      = var.region
  partition   = local.partition
  alert_email = var.alert_email

  enable_access_analyzer_alerts = var.enable_access_analyzer
}

module "homelab_queue" {
  source = "./modules/homelab-queue"
  count  = var.enable_homelab_queue ? 1 : 0

  name_prefix          = var.project
  topic_arn            = module.security_alerts.topic_arn
  allowed_source_cidrs = var.homelab_source_cidrs
}

module "cost_guardrails" {
  source = "./modules/cost-guardrails"

  name_prefix        = var.project
  alert_email        = var.alert_email
  monthly_budget_usd = var.monthly_budget_usd
}
