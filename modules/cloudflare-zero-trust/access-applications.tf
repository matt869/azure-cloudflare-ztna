resource "cloudflare_zero_trust_access_application" "portal" {
  account_id                 = var.cloudflare_account_id
  name                       = "${local.name_prefix}-internal-portal"
  domain                     = local.app_subdomains.portal
  type                       = "self_hosted"
  session_duration           = try(local.engineering_policy.session_duration, var.session_duration)
  auto_redirect_to_identity  = var.enable_entra_idp
  http_only_cookie_attribute = true
  enable_binding_cookie      = true
  app_launcher_visible       = true
  allowed_idps               = local.allowed_idp_ids
}

resource "cloudflare_zero_trust_access_application" "api" {
  account_id                 = var.cloudflare_account_id
  name                       = "${local.name_prefix}-internal-api"
  domain                     = local.app_subdomains.api
  type                       = "self_hosted"
  session_duration           = try(local.engineering_policy.session_duration, var.session_duration)
  auto_redirect_to_identity  = false
  http_only_cookie_attribute = true
  enable_binding_cookie      = false
  app_launcher_visible       = false
  allowed_idps               = local.allowed_idp_ids
}

resource "cloudflare_zero_trust_access_application" "ssh" {
  account_id                 = var.cloudflare_account_id
  name                       = "${local.name_prefix}-bastion-ssh"
  domain                     = local.app_subdomains.ssh
  type                       = "ssh"
  session_duration           = "4h"
  auto_redirect_to_identity  = var.enable_entra_idp
  http_only_cookie_attribute = true
  app_launcher_visible       = true
  allowed_idps               = local.allowed_idp_ids
}
