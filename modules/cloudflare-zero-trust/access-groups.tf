locals {
  effective_contractor_emails = distinct(concat(
    var.contractor_emails,
    try(local.contractors_policy.allowlist.emails, [])
  ))

  effective_email_domains = distinct(concat(
    var.allowed_email_domains,
    try(local.engineering_policy.allowlist.email_domains, [])
  ))
}

resource "cloudflare_zero_trust_access_group" "engineering" {
  account_id = var.cloudflare_account_id
  name       = "${local.name_prefix}-engineering"

  include {
    email_domain = local.effective_email_domains

    dynamic "azure_ad" {
      for_each = var.enable_entra_idp && var.entra_engineering_group_id != "" ? [1] : []
      content {
        id                   = var.entra_engineering_group_id
        identity_provider_id = cloudflare_zero_trust_access_identity_provider.entra_id[0].id
      }
    }
  }
}

resource "cloudflare_zero_trust_access_group" "contractors" {
  count      = length(local.effective_contractor_emails) > 0 ? 1 : 0
  account_id = var.cloudflare_account_id
  name       = "${local.name_prefix}-contractors"

  include {
    email = local.effective_contractor_emails
  }

  require {
    geo = try(local.contractors_policy.require.countries, var.allowed_countries)
  }
}

resource "cloudflare_zero_trust_access_service_token" "ci_automation" {
  for_each   = { for t in try(local.service_tokens_cfg.tokens, []) : t.name => t }
  account_id = var.cloudflare_account_id
  name       = "${local.name_prefix}-${each.value.name}"
  duration   = try(each.value.duration, "8760h")
}
