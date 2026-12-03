terraform {
  required_version = ">= 1.6.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.116"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 4.40"
    }
  }
}

provider "azurerm" {
  features {
    key_vault {
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }
  }
}

provider "cloudflare" {}

variable "project_name" {
  description = "Project name prefix."
  type        = string
  default     = "ztna"
}

variable "environment" {
  description = "Environment name."
  type        = string
  default     = "prod"
}

variable "location" {
  description = "Azure region."
  type        = string
  default     = "eastus2"
}

variable "azure_tenant_id" {
  description = "Azure AD / Entra ID tenant UUID."
  type        = string
}

variable "cloudflare_account_id" {
  description = "Cloudflare Account ID."
  type        = string
}

variable "cloudflare_zone_id" {
  description = "Cloudflare DNS Zone ID."
  type        = string
}

variable "domain" {
  description = "Base domain managed by Cloudflare."
  type        = string
}

variable "vnet_address_space" {
  description = "VNet CIDR."
  type        = list(string)
  default     = ["10.60.0.0/16"]
}

variable "connector_subnet_prefix" {
  description = "Connector subnet CIDR."
  type        = string
  default     = "10.60.1.0/24"
}

variable "origin_subnet_prefix" {
  description = "Origin subnet CIDR."
  type        = string
  default     = "10.60.2.0/24"
}

variable "connector_count" {
  description = "Number of cloudflared connector VMs."
  type        = number
  default     = 3
}

variable "connector_vm_size" {
  description = "VM size for connectors."
  type        = string
  default     = "Standard_D2s_v3"
}

variable "origin_vm_size" {
  description = "VM size for origin app."
  type        = string
  default     = "Standard_D2s_v3"
}

variable "origin_service_port" {
  description = "Private origin HTTP service port."
  type        = number
  default     = 8080
}

variable "ssh_public_key" {
  description = "Optional SSH public key for VMs."
  type        = string
  default     = ""
}

variable "enable_entra_idp" {
  description = "Enable Entra ID identity provider integration."
  type        = bool
  default     = false
}

variable "entra_client_id" {
  description = "Entra ID client ID."
  type        = string
  default     = ""
}

variable "entra_client_secret" {
  description = "Entra ID client secret."
  type        = string
  default     = ""
  sensitive   = true
}

variable "alert_email" {
  description = "SecOps alert email."
  type        = string
  default     = "secops-prod@example.com"
}

locals {
  origin_private_ip = cidrhost(var.origin_subnet_prefix, 10)
}

module "cloudflare_zero_trust" {
  source = "../../modules/cloudflare-zero-trust"

  project_name          = var.project_name
  environment           = var.environment
  cloudflare_account_id = var.cloudflare_account_id
  cloudflare_zone_id    = var.cloudflare_zone_id
  domain                = var.domain
  origin_private_ip     = local.origin_private_ip
  origin_service_port   = var.origin_service_port
  origin_subnet_cidr    = var.origin_subnet_prefix
  enable_entra_idp      = var.enable_entra_idp
  entra_tenant_id       = var.azure_tenant_id
  entra_client_id       = var.entra_client_id
  entra_client_secret   = var.entra_client_secret
  policies_dir          = "${path.module}/../../policies"
}

module "azure_origin" {
  source = "../../modules/azure-origin"

  project_name               = var.project_name
  environment                = var.environment
  location                   = var.location
  tenant_id                  = var.azure_tenant_id
  vnet_address_space         = var.vnet_address_space
  connector_subnet_prefix    = var.connector_subnet_prefix
  origin_subnet_prefix       = var.origin_subnet_prefix
  connector_count            = var.connector_count
  connector_vm_size          = var.connector_vm_size
  origin_vm_size             = var.origin_vm_size
  origin_service_port        = var.origin_service_port
  origin_private_ip          = local.origin_private_ip
  ssh_public_key             = var.ssh_public_key
  tunnel_id                  = module.cloudflare_zero_trust.tunnel_id
  tunnel_token               = module.cloudflare_zero_trust.tunnel_token
  key_vault_purge_protection = true
}

module "observability" {
  source = "../../modules/observability"

  project_name          = var.project_name
  environment           = var.environment
  location              = var.location
  resource_group_name   = module.azure_origin.resource_group_name
  key_vault_id          = module.azure_origin.key_vault_id
  connector_vm_ids      = module.azure_origin.connector_vm_ids
  log_retention_days    = 365
  alert_email           = var.alert_email
  cloudflare_account_id = var.cloudflare_account_id
}
