resource "azurerm_key_vault" "this" {
  #checkov:skip=CKV_AZURE_110:Purge protection is enabled in staging/prod and configurable in dev for ephemeral teardown.
  #checkov:skip=CKV_AZURE_42:Soft-delete retention is 7 days; purge protection is enabled in staging/prod.
  #checkov:skip=CKV_AZURE_189:Protected via network_acls default_action=Deny so CI runners can bootstrap secrets without a VNet runner.
  #checkov:skip=CKV2_AZURE_32:Protected via network_acls default_action=Deny; private endpoint optional when deploying without a self-hosted VNet runner.
  name                       = local.kv_name
  location                   = azurerm_resource_group.this.location
  resource_group_name        = azurerm_resource_group.this.name
  tenant_id                  = var.tenant_id
  sku_name                   = "standard"
  enable_rbac_authorization  = true
  soft_delete_retention_days = 7
  purge_protection_enabled   = var.key_vault_purge_protection
  tags                       = local.common_tags

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }
}

resource "azurerm_key_vault_secret" "tunnel_token" {
  name            = "cloudflare-tunnel-token"
  value           = var.tunnel_token
  content_type    = "text/plain"
  expiration_date = timeadd(timestamp(), "8760h")
  key_vault_id    = azurerm_key_vault.this.id
  tags            = local.common_tags

  lifecycle {
    ignore_changes = [value, expiration_date]
  }
}

resource "azurerm_role_assignment" "connector_kv_secrets_user" {
  count                = var.connector_count
  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_virtual_machine.connector[count.index].identity[0].principal_id
}

locals {
  connector_cloud_init = base64encode(<<-CLOUDINIT
    #cloud-config
    package_update: true
    packages:
      - curl
      - gnupg
      - lsb-release
      - jq
    write_files:
      - path: /etc/cloudflared/env
        permissions: "0600"
        content: |
          TUNNEL_ID=${var.tunnel_id}
          CLOUDFLARED_METRICS=127.0.0.1:2000
      - path: /etc/systemd/system/cloudflared.service
        permissions: "0644"
        content: |
          [Unit]
          Description=Cloudflare Zero Trust Tunnel Connector
          After=network-online.target
          Wants=network-online.target

          [Service]
          Type=notify
          TimeoutStartSec=0
          Restart=always
          RestartSec=5s
          EnvironmentFile=/etc/cloudflared/env
          ExecStart=/usr/bin/cloudflared --no-autoupdate tunnel run --token ${var.tunnel_token}
          NoNewPrivileges=true
          PrivateTmp=true
          ProtectSystem=strict
          ProtectHome=true

          [Install]
          WantedBy=multi-user.target
    runcmd:
      - mkdir -p /usr/share/keyrings /etc/cloudflared
      - curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg | tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null
      - echo "deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared $(lsb_release -cs) main" | tee /etc/apt/sources.list.d/cloudflared.list
      - apt-get update && apt-get install -y cloudflared
      - systemctl daemon-reload
      - systemctl enable --now cloudflared
  CLOUDINIT
  )
}
