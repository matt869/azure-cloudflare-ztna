resource "random_id" "tunnel_secret" {
  byte_length = 32
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "this" {
  account_id = var.cloudflare_account_id
  name       = "${local.name_prefix}-tunnel"
  secret     = random_id.tunnel_secret.b64_std
  config_src = "cloudflare"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "this" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id

  config {
    warp_routing {
      enabled = true
    }

    origin_request {
      connect_timeout          = "30s"
      tls_timeout              = "10s"
      tcp_keep_alive           = "30s"
      keep_alive_connections   = 100
      keep_alive_timeout       = "90s"
      no_happy_eyeballs        = false
      disable_chunked_encoding = false
    }

    ingress_rule {
      hostname = local.app_subdomains.portal
      service  = "http://${var.origin_private_ip}:${var.origin_service_port}"
    }

    ingress_rule {
      hostname = local.app_subdomains.api
      service  = "http://${var.origin_private_ip}:${var.origin_service_port}"
    }

    ingress_rule {
      hostname = local.app_subdomains.ssh
      service  = "ssh://${var.origin_private_ip}:22"
    }

    ingress_rule {
      service = "http_status:404"
    }
  }
}

resource "cloudflare_zero_trust_tunnel_cloudflared_route" "origin_subnet" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id
  network    = var.origin_subnet_cidr
  comment    = "Private Azure origin subnet (${var.environment}) via Cloudflare Tunnel"
}
