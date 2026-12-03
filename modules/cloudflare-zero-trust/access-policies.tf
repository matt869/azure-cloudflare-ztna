# Engineering allow policy for Portal
resource "cloudflare_zero_trust_access_policy" "portal_engineering" {
  account_id     = var.cloudflare_account_id
  application_id = cloudflare_zero_trust_access_application.portal.id
  name           = "${local.name_prefix}-portal-engineering-allow"
  precedence     = 1
  decision       = "allow"

  include {
    group = [cloudflare_zero_trust_access_group.engineering.id]
  }

  require {
    geo = try(local.engineering_policy.require.countries, var.allowed_countries)
  }
}

# Scoped contractor allow policy for Portal (only when contractor group exists)
resource "cloudflare_zero_trust_access_policy" "portal_contractors" {
  count          = length(cloudflare_zero_trust_access_group.contractors) > 0 ? 1 : 0
  account_id     = var.cloudflare_account_id
  application_id = cloudflare_zero_trust_access_application.portal.id
  name           = "${local.name_prefix}-portal-contractors-allow"
  precedence     = 2
  decision       = "allow"

  include {
    group = [cloudflare_zero_trust_access_group.contractors[0].id]
  }

  require {
    geo = try(local.contractors_policy.require.countries, var.allowed_countries)
  }
}

# Engineering allow policy for Internal API
resource "cloudflare_zero_trust_access_policy" "api_engineering" {
  account_id     = var.cloudflare_account_id
  application_id = cloudflare_zero_trust_access_application.api.id
  name           = "${local.name_prefix}-api-engineering-allow"
  precedence     = 1
  decision       = "allow"

  include {
    group = [cloudflare_zero_trust_access_group.engineering.id]
  }
}

# Non-identity service token policy for CI/CD and automated health checks on Internal API
resource "cloudflare_zero_trust_access_policy" "api_service_tokens" {
  count          = length(cloudflare_zero_trust_access_service_token.ci_automation) > 0 ? 1 : 0
  account_id     = var.cloudflare_account_id
  application_id = cloudflare_zero_trust_access_application.api.id
  name           = "${local.name_prefix}-api-service-tokens"
  precedence     = 2
  decision       = "non_identity"

  include {
    service_token = [for t in cloudflare_zero_trust_access_service_token.ci_automation : t.id]
  }
}

# Strict engineering-only SSH policy
resource "cloudflare_zero_trust_access_policy" "ssh_engineering" {
  account_id     = var.cloudflare_account_id
  application_id = cloudflare_zero_trust_access_application.ssh.id
  name           = "${local.name_prefix}-ssh-engineering-allow"
  precedence     = 1
  decision       = "allow"

  include {
    group = [cloudflare_zero_trust_access_group.engineering.id]
  }

  require {
    geo = try(local.engineering_policy.require.countries, var.allowed_countries)
  }
}

# Cloudflare Gateway DNS & HTTP egress policies loaded from policies/gateway/egress.yaml
resource "cloudflare_zero_trust_gateway_policy" "egress" {
  for_each = var.enable_gateway_policies ? {
    for idx, rule in try(local.gateway_egress_cfg.rules, []) : rule.name => merge(rule, { precedence = idx + 1 })
  } : {}

  account_id  = var.cloudflare_account_id
  name        = "${local.name_prefix}-${each.value.name}"
  description = each.value.description
  precedence  = each.value.precedence
  enabled     = try(each.value.enabled, true)
  action      = each.value.action
  filters     = each.value.filters
  traffic     = each.value.traffic
}
