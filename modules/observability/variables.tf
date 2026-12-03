variable "project_name" {
  description = "Base name prefix for observability resources."
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev, staging, prod)."
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "location" {
  description = "Azure region for observability resources."
  type        = string
}

variable "resource_group_name" {
  description = "Name of the Azure resource group."
  type        = string
}

variable "key_vault_id" {
  description = "Resource ID of the Azure Key Vault to audit."
  type        = string
}

variable "connector_vm_ids" {
  description = "List of cloudflared connector VM resource IDs to monitor."
  type        = list(string)
}

variable "log_retention_days" {
  description = "Log Analytics workspace retention period in days."
  type        = number
  default     = 30
}

variable "alert_email" {
  description = "Email address for Azure Monitor Zero Trust gateway alerts."
  type        = string
  default     = "secops@example.com"
}

variable "cloudflare_account_id" {
  description = "Cloudflare Account ID (used when enable_cloudflare_logpush is true)."
  type        = string
  default     = ""
}

variable "enable_cloudflare_logpush" {
  description = "Enable Cloudflare Logpush jobs for Access requests and Gateway HTTP/DNS logs."
  type        = bool
  default     = false
}

variable "logpush_destination_conf" {
  description = "Cloudflare Logpush Azure Blob SAS destination URI (required if enable_cloudflare_logpush is true)."
  type        = string
  default     = ""
  sensitive   = true
}

variable "tags" {
  description = "Common tags applied to observability resources."
  type        = map(string)
  default     = {}
}
