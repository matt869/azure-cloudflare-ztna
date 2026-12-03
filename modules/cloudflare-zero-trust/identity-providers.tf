resource "cloudflare_zero_trust_access_identity_provider" "entra_id" {
  count      = var.enable_entra_idp ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = "${local.name_prefix}-entra-id"
  type       = "azureAD"

  config {
    client_id      = var.entra_client_id
    client_secret  = var.entra_client_secret
    directory_id   = var.entra_tenant_id
    support_groups = true
    pkce_enabled   = true
  }
}
