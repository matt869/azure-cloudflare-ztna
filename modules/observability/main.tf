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

locals {
  name_prefix = "${var.project_name}-${var.environment}"

  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      ZeroTrust   = "Cloudflare-ZTNA"
    },
    var.tags
  )

  storage_name_raw = lower(replace("${var.project_name}${var.environment}ztlogs", "/[^a-zA-Z0-9]/", ""))
  storage_name     = substr(local.storage_name_raw, 0, min(length(local.storage_name_raw), 24))
}

resource "azurerm_log_analytics_workspace" "this" {
  name                = "law-${local.name_prefix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_retention_days
  tags                = local.common_tags
}

resource "azurerm_storage_account" "audit_logs" {
  #checkov:skip=CKV2_AZURE_1:Uses Azure-managed AES-256 platform encryption; CMK optional for regulated deployments.
  #checkov:skip=CKV2_AZURE_33:Public network access is disabled; private endpoint optional when deploying with a self-hosted VNet runner.
  name                            = local.storage_name
  resource_group_name             = var.resource_group_name
  location                        = var.location
  account_tier                    = "Standard"
  account_replication_type        = "GRS"
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  public_network_access_enabled   = false
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = false
  tags                            = local.common_tags

  blob_properties {
    delete_retention_policy {
      days = 7
    }
    container_delete_retention_policy {
      days = 7
    }
  }

  sas_policy {
    expiration_period = "01.00:00:00"
  }

  queue_properties {
    logging {
      delete                = true
      read                  = true
      write                 = true
      version               = "1.0"
      retention_policy_days = 7
    }
  }
}

resource "azurerm_storage_container" "ztna_logs" {
  #checkov:skip=CKV2_AZURE_21:Shared Key auth is disabled (CKV2_AZURE_40), so legacy Log Analytics storage insights is omitted.
  name                  = "ztna-logs"
  storage_account_name  = azurerm_storage_account.audit_logs.name
  container_access_type = "private"
}

resource "azurerm_monitor_diagnostic_setting" "key_vault" {
  name                       = "diag-kv-${local.name_prefix}"
  target_resource_id         = var.key_vault_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id

  enabled_log {
    category = "AuditEvent"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

resource "azurerm_monitor_action_group" "secops" {
  name                = "ag-secops-${local.name_prefix}"
  resource_group_name = var.resource_group_name
  short_name          = "ztna-secops"
  tags                = local.common_tags

  email_receiver {
    name                    = "secops-primary"
    email_address           = var.alert_email
    use_common_alert_schema = true
  }
}

resource "azurerm_monitor_metric_alert" "connector_high_cpu" {
  count               = length(var.connector_vm_ids)
  name                = "alert-cfd-cpu-${local.name_prefix}-${count.index + 1}"
  resource_group_name = var.resource_group_name
  scopes              = [var.connector_vm_ids[count.index]]
  description         = "Alerts when a cloudflared connector VM exceeds 85% CPU for 15 minutes."
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"
  tags                = local.common_tags

  criteria {
    metric_namespace = "Microsoft.Compute/virtualMachines"
    metric_name      = "Percentage CPU"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 85
  }

  action {
    action_group_id = azurerm_monitor_action_group.secops.id
  }
}

resource "cloudflare_logpush_job" "access_requests" {
  count                       = var.enable_cloudflare_logpush ? 1 : 0
  account_id                  = var.cloudflare_account_id
  name                        = "${local.name_prefix}-access-requests"
  dataset                     = "access_requests"
  destination_conf            = var.logpush_destination_conf
  enabled                     = true
  max_upload_interval_seconds = 30
}

resource "cloudflare_logpush_job" "gateway_http" {
  count                       = var.enable_cloudflare_logpush ? 1 : 0
  account_id                  = var.cloudflare_account_id
  name                        = "${local.name_prefix}-gateway-http"
  dataset                     = "gateway_http"
  destination_conf            = var.logpush_destination_conf
  enabled                     = true
  max_upload_interval_seconds = 30
}
