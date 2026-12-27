variable "application_name" {
  type        = string
  description = "Application name: used for namespace and service account"

  validation {
    /*
      valid kubernetes namespace
      - must start and end with alphanumeric character
      - lowercase alphanumeric characters
      - hyphens
    */
    condition     = can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", var.application_name))
    error_message = "application_name must be a valid kubernetes namespace name"
  }
}

variable "cluster_name" {
  type        = string
  description = "EKS cluster name: prefixed to the IAM names"
}

variable "bucket_name" {
  type        = string
  description = "S3 bucket name that the application can access"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "bucket_name must be a valid S3 bucket name"
  }
}

variable "oidc_provider_arn" {
  type        = string
  description = "ARN of the cluster OIDC provider"
}

variable "oidc_provider" {
  type        = string
  description = "Cluster OIDC issuer"
}

variable "tags" {
  type        = map(string)
  description = "Tags for AWS resources"
  default     = {}
}
