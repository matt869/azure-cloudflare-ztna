variable "project_name" {
  description = "Base name prefix for Azure resources."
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
  description = "Azure region for all origin and connector resources."
  type        = string
}

variable "tenant_id" {
  description = "Azure AD / Entra ID tenant UUID."
  type        = string
}

variable "vnet_address_space" {
  description = "CIDR block for the private ZTNA virtual network."
  type        = list(string)
  default     = ["10.40.0.0/16"]
}

variable "connector_subnet_prefix" {
  description = "CIDR prefix for the cloudflared connector subnet."
  type        = string
  default     = "10.40.1.0/24"
}

variable "origin_subnet_prefix" {
  description = "CIDR prefix for the private origin workload subnet."
  type        = string
  default     = "10.40.2.0/24"
}

variable "connector_count" {
  description = "Number of HA cloudflared connector VMs to deploy."
  type        = number
  default     = 2

  validation {
    condition     = var.connector_count >= 1 && var.connector_count <= 5
    error_message = "connector_count must be between 1 and 5."
  }
}

variable "connector_vm_size" {
  description = "Azure VM SKU for cloudflared connector nodes."
  type        = string
  default     = "Standard_B2s"
}

variable "origin_vm_size" {
  description = "Azure VM SKU for the private origin application VM."
  type        = string
  default     = "Standard_B2s"
}

variable "admin_username" {
  description = "Local Linux admin username for SSH access via Cloudflare Tunnel."
  type        = string
  default     = "ztnaadmin"
}

variable "ssh_public_key" {
  description = "SSH public key for VM authentication (password auth is disabled). If empty, a key pair is generated."
  type        = string
  default     = ""
}

variable "origin_service_port" {
  description = "TCP port on which the private origin application listens."
  type        = number
  default     = 8080
}

variable "origin_private_ip" {
  description = "Static private IP for the origin VM. Defaults to host .10 in origin_subnet_prefix."
  type        = string
  default     = ""
}

variable "tunnel_id" {
  description = "Cloudflare Tunnel UUID created by the cloudflare-zero-trust module."
  type        = string
}

variable "tunnel_token" {
  description = "Cloudflare Tunnel token stored in Azure Key Vault for cloudflared."
  type        = string
  sensitive   = true
}

variable "key_vault_purge_protection" {
  description = "Enable Key Vault purge protection (recommended true for staging/prod)."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Common tags applied to all Azure resources."
  type        = map(string)
  default     = {}
}
