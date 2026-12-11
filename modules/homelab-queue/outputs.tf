output "queue_url" {
  description = "URL the home-lab poller reads."
  value       = aws_sqs_queue.alerts.id
}

output "poller_user" {
  description = "IAM user to create the poller's access key for."
  value       = aws_iam_user.poller.name
}
