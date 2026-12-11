variable "name_prefix" {
  description = "Prefix for resource names."
  type        = string
}

variable "account_id" {
  description = "AWS account ID."
  type        = string
}

variable "region" {
  description = "AWS Region."
  type        = string
}

variable "partition" {
  description = "AWS partition."
  type        = string
}

variable "alert_email" {
  description = "Email address subscribed to the alerts topic."
  type        = string
}

variable "enable_access_analyzer_alerts" {
  description = "Create the rule that forwards Access Analyzer findings."
  type        = bool
}
