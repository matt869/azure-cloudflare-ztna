resource "tls_private_key" "generated_ssh" {
  count     = var.ssh_public_key == "" ? 1 : 0
  algorithm = "ED25519"
}

locals {
  effective_ssh_public_key = var.ssh_public_key != "" ? var.ssh_public_key : tls_private_key.generated_ssh[0].public_key_openssh
  effective_origin_ip      = var.origin_private_ip != "" ? var.origin_private_ip : cidrhost(var.origin_subnet_prefix, 10)

  origin_cloud_init = base64encode(<<-CLOUDINIT
    #cloud-config
    package_update: true
    packages:
      - nginx
      - jq
    write_files:
      - path: /etc/nginx/sites-available/ztna-origin
        content: |
          server {
              listen ${var.origin_service_port} default_server;
              server_name _;

              location /healthz {
                  default_type application/json;
                  return 200 '{"status":"ok","environment":"${var.environment}"}';
              }

              location / {
                  default_type text/html;
                  return 200 '<h1>Azure Private Origin (${var.environment})</h1><p>Protected by Cloudflare Zero Trust Tunnel.</p>';
              }
          }
    runcmd:
      - ln -sf /etc/nginx/sites-available/ztna-origin /etc/nginx/sites-enabled/default
      - systemctl enable nginx
      - systemctl restart nginx
  CLOUDINIT
  )
}

# Private Origin NIC (intentionally NO public IP)
resource "azurerm_network_interface" "origin" {
  name                = "nic-origin-${local.name_prefix}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.common_tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.origin.id
    private_ip_address_allocation = "Static"
    private_ip_address            = local.effective_origin_ip
  }
}

resource "azurerm_linux_virtual_machine" "origin" {
  name                            = "vm-origin-${local.name_prefix}"
  resource_group_name             = azurerm_resource_group.this.name
  location                        = azurerm_resource_group.this.location
  size                            = var.origin_vm_size
  admin_username                  = var.admin_username
  disable_password_authentication = true
  allow_extension_operations      = false
  network_interface_ids           = [azurerm_network_interface.origin.id]
  custom_data                     = local.origin_cloud_init
  tags                            = local.common_tags

  admin_ssh_key {
    username   = var.admin_username
    public_key = local.effective_ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  identity {
    type = "SystemAssigned"
  }
}

# HA Cloudflared Connector NICs (intentionally NO public IPs)
resource "azurerm_network_interface" "connector" {
  count               = var.connector_count
  name                = "nic-cfd-${local.name_prefix}-${count.index + 1}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.common_tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.connector.id
    private_ip_address_allocation = "Dynamic"
  }
}

resource "azurerm_linux_virtual_machine" "connector" {
  count                           = var.connector_count
  name                            = "vm-cfd-${local.name_prefix}-${count.index + 1}"
  resource_group_name             = azurerm_resource_group.this.name
  location                        = azurerm_resource_group.this.location
  size                            = var.connector_vm_size
  admin_username                  = var.admin_username
  disable_password_authentication = true
  allow_extension_operations      = false
  network_interface_ids           = [azurerm_network_interface.connector[count.index].id]
  custom_data                     = local.connector_cloud_init
  tags                            = local.common_tags

  admin_ssh_key {
    username   = var.admin_username
    public_key = local.effective_ssh_public_key
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  identity {
    type = "SystemAssigned"
  }

  depends_on = [
    azurerm_key_vault_secret.tunnel_token,
    azurerm_nat_gateway_public_ip_association.this
  ]
}
