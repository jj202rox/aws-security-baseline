output "analyzer_arn" {
  description = "ARN of the Access Analyzer."
  value       = try(aws_accessanalyzer_analyzer.this[0].arn, null)
}
