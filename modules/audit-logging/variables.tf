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
  description = "AWS partition (aws, aws-us-gov, ...)."
  type        = string
}

variable "log_retention_days" {
  description = "Days before log objects expire."
  type        = number
}

variable "force_destroy" {
  description = "Allow destroying the bucket while it still holds logs."
  type        = bool
}
