output "cloudtrail_arn" {
  description = "ARN of the CloudTrail trail."
  value       = module.audit_logging.trail_arn
}

output "cloudtrail_bucket" {
  description = "S3 bucket that stores CloudTrail logs."
  value       = module.audit_logging.bucket_name
}

output "alerts_topic_arn" {
  description = "SNS topic that receives security alerts."
  value       = module.security_alerts.topic_arn
}

output "access_analyzer_arn" {
  description = "ARN of the account-level IAM Access Analyzer."
  value       = module.account_guardrails.analyzer_arn
}

output "alert_rules" {
  description = "EventBridge rules that send security alerts."
  value       = module.security_alerts.rule_names
}
