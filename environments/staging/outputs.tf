output "tunnel_id" {
  description = "Cloudflare Tunnel UUID."
  value       = module.cloudflare_zero_trust.tunnel_id
}

output "tunnel_cname" {
  description = "Cloudflare Tunnel CNAME target."
  value       = module.cloudflare_zero_trust.tunnel_cname
}

output "application_urls" {
  description = "Protected Zero Trust application URLs."
  value       = module.cloudflare_zero_trust.application_urls
}

output "origin_private_ip" {
  description = "Private IP of the Azure origin VM."
  value       = module.azure_origin.origin_private_ip
}

output "connector_private_ips" {
  description = "Private IPs of cloudflared connector VMs."
  value       = module.azure_origin.connector_private_ips
}

output "key_vault_name" {
  description = "Azure Key Vault name."
  value       = module.azure_origin.key_vault_name
}

output "log_analytics_workspace_name" {
  description = "Azure Log Analytics workspace name."
  value       = module.observability.log_analytics_workspace_name
}
