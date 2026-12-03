output "tunnel_id" {
  description = "Cloudflare Tunnel UUID."
  value       = cloudflare_zero_trust_tunnel_cloudflared.this.id
}

output "tunnel_name" {
  description = "Cloudflare Tunnel name."
  value       = cloudflare_zero_trust_tunnel_cloudflared.this.name
}

output "tunnel_cname" {
  description = "Cloudflare Tunnel CNAME target (*.cfargotunnel.com)."
  value       = cloudflare_zero_trust_tunnel_cloudflared.this.cname
}

output "tunnel_token" {
  description = "Cloudflare Tunnel run token for cloudflared connectors."
  value       = cloudflare_zero_trust_tunnel_cloudflared.this.tunnel_token
  sensitive   = true
}

output "application_urls" {
  description = "Map of protected Zero Trust application HTTPS hostnames."
  value       = { for k, host in local.app_subdomains : k => "https://${host}" }
}

output "application_ids" {
  description = "Map of Cloudflare Access application IDs."
  value = {
    portal = cloudflare_zero_trust_access_application.portal.id
    api    = cloudflare_zero_trust_access_application.api.id
    ssh    = cloudflare_zero_trust_access_application.ssh.id
  }
}

output "service_token_ids" {
  description = "Map of generated Cloudflare Access service token IDs."
  value       = { for k, t in cloudflare_zero_trust_access_service_token.ci_automation : k => t.id }
}

output "service_token_client_ids" {
  description = "Map of Cloudflare Access service token Client IDs."
  value       = { for k, t in cloudflare_zero_trust_access_service_token.ci_automation : k => t.client_id }
}

output "service_token_client_secrets" {
  description = "Map of Cloudflare Access service token Client Secrets."
  value       = { for k, t in cloudflare_zero_trust_access_service_token.ci_automation : k => t.client_secret }
  sensitive   = true
}
