output "topic_arn" {
  description = "ARN of the alerts topic."
  value       = aws_sns_topic.alerts.arn
}

output "rule_names" {
  description = "Names of the EventBridge alert rules."
  value       = local.all_rule_names
}
