variable "project_name" {
  description = "Base name prefix for Cloudflare Zero Trust resources."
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

variable "cloudflare_account_id" {
  description = "Cloudflare Account ID."
  type        = string
}

variable "cloudflare_zone_id" {
  description = "Cloudflare DNS Zone ID for protected application hostnames."
  type        = string
}

variable "domain" {
  description = "Base DNS domain managed in Cloudflare (e.g., example.com)."
  type        = string
}

variable "origin_private_ip" {
  description = "Private IP address of the Azure origin VM."
  type        = string
}

variable "origin_service_port" {
  description = "TCP port of the private HTTP origin service."
  type        = number
  default     = 8080
}

variable "origin_subnet_cidr" {
  description = "Private CIDR routed through the Cloudflare Tunnel for WARP/private network access."
  type        = string
  default     = "10.40.2.0/24"
}

variable "allowed_email_domains" {
  description = "Corporate email domains allowed into engineering access groups."
  type        = list(string)
  default     = ["corp.example.com"]
}

variable "contractor_emails" {
  description = "Explicitly allowlisted contractor email addresses."
  type        = list(string)
  default     = []
}

variable "allowed_countries" {
  description = "ISO-3166-1 alpha-2 country codes required by Zero Trust access policies."
  type        = list(string)
  default     = ["US", "CA", "GB", "SG"]
}

variable "session_duration" {
  description = "Cloudflare Access session TTL (e.g., 8h, 24h)."
  type        = string
  default     = "8h"
}

variable "enable_entra_idp" {
  description = "Configure Microsoft Entra ID (Azure AD) as the Cloudflare Access IdP."
  type        = bool
  default     = false
}

variable "entra_tenant_id" {
  description = "Microsoft Entra ID directory (tenant) UUID."
  type        = string
  default     = ""
}

variable "entra_client_id" {
  description = "Microsoft Entra ID application (client) ID."
  type        = string
  default     = ""
}

variable "entra_client_secret" {
  description = "Microsoft Entra ID application client secret."
  type        = string
  default     = ""
  sensitive   = true
}

variable "entra_engineering_group_id" {
  description = "Optional Entra ID security group object ID for engineering access."
  type        = string
  default     = ""
}

variable "policies_dir" {
  description = "Path to the YAML policies directory."
  type        = string
}

variable "enable_gateway_policies" {
  description = "Create Cloudflare Gateway DNS/HTTP egress filtering policies."
  type        = bool
  default     = true
}
