locals {
  name_prefix = "${var.project_name}-${var.environment}"

  engineering_policy = yamldecode(file("${var.policies_dir}/access/engineering.yaml"))
  contractors_policy = yamldecode(file("${var.policies_dir}/access/contractors.yaml"))
  service_tokens_cfg = yamldecode(file("${var.policies_dir}/access/service-tokens.yaml"))
  gateway_egress_cfg = yamldecode(file("${var.policies_dir}/gateway/egress.yaml"))

  app_subdomains = {
    portal = "${var.environment}-app.${var.domain}"
    api    = "${var.environment}-api.${var.domain}"
    ssh    = "${var.environment}-ssh.${var.domain}"
  }

  allowed_idp_ids = var.enable_entra_idp ? [cloudflare_zero_trust_access_identity_provider.entra_id[0].id] : []
}
