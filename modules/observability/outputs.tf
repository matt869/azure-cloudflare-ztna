output "log_analytics_workspace_id" {
  description = "Resource ID of the Azure Log Analytics workspace."
  value       = azurerm_log_analytics_workspace.this.id
}

output "log_analytics_workspace_name" {
  description = "Name of the Azure Log Analytics workspace."
  value       = azurerm_log_analytics_workspace.this.name
}

output "audit_storage_account_id" {
  description = "Resource ID of the ZTNA audit log storage account."
  value       = azurerm_storage_account.audit_logs.id
}

output "action_group_id" {
  description = "Resource ID of the SecOps Azure Monitor action group."
  value       = azurerm_monitor_action_group.secops.id
}
