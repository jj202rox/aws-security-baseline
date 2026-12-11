variable "region" {
  description = "The project's single allowed AWS Region."
  type        = string
  default     = "us-east-2"
}

variable "aws_profile" {
  description = "AWS CLI profile to use locally. Leave null to use environment credentials."
  type        = string
  default     = null
}

variable "project" {
  description = "Name prefix for every resource."
  type        = string
  default     = "security-baseline"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,24}$", var.project))
    error_message = "Use 3-24 lowercase letters, digits or hyphens (it becomes part of S3 bucket names)."
  }
}

variable "alert_email" {
  description = "Email address that receives security and budget alerts. Keep it in terraform.tfvars, which is not committed."
  type        = string

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.alert_email))
    error_message = "alert_email must be a valid email address."
  }
}

variable "monthly_budget_usd" {
  description = "Monthly spend (before credits) that triggers budget alerts."
  type        = number
  default     = 5
}

variable "log_retention_days" {
  description = "Days to keep CloudTrail logs in S3 before they expire."
  type        = number
  default     = 90
}

variable "enable_access_analyzer" {
  description = "Create an IAM Access Analyzer and alert on its findings. Off by default: the new-experience free plan's SCP denies all Access Analyzer actions. Turn on for standard accounts."
  type        = bool
  default     = false
}

variable "force_destroy_buckets" {
  description = "Let terraform destroy delete buckets that still contain logs. True keeps teardown to one command."
  type        = bool
  default     = true
}

variable "enable_homelab_queue" {
  description = "Copy alerts to an SQS queue that a home-lab poller (n8n) reads, with no inbound exposure."
  type        = bool
  default     = false
}

variable "homelab_source_cidrs" {
  description = "Optional public CIDRs the home-lab poller may call from."
  type        = list(string)
  default     = []
}
