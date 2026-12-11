variable "name_prefix" {
  description = "Prefix for resource names."
  type        = string
}

variable "enable_access_analyzer" {
  description = "Create the account-level IAM Access Analyzer."
  type        = bool
}
