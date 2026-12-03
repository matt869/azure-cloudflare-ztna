resource "cloudflare_record" "tunnel_apps" {
  for_each = local.app_subdomains

  zone_id = var.cloudflare_zone_id
  name    = trimsuffix(each.value, ".${var.domain}")
  content = cloudflare_zero_trust_tunnel_cloudflared.this.cname
  type    = "CNAME"
  proxied = true
  ttl     = 1
  comment = "Managed by Terraform: Cloudflare Zero Trust Tunnel (${var.environment})"
}
