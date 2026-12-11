variable "name_prefix" {
  description = "Prefix for resource names."
  type        = string
}

variable "topic_arn" {
  description = "SNS topic whose alerts are copied to the queue."
  type        = string
}

variable "allowed_source_cidrs" {
  description = "Optional public CIDRs the poller may call from (for example the home lab's public IP). Empty allows any source; the key is still limited to this one queue."
  type        = list(string)
  default     = []
}
