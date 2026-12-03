locals {
  name_prefix = "${var.project_name}-${var.environment}"

  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      ZeroTrust   = "Cloudflare-ZTNA"
    },
    var.tags
  )

  # Key Vault names must be 3-24 alphanumeric/hyphen chars globally unique
  kv_name_raw = lower(replace("${var.project_name}${var.environment}kv", "/[^a-zA-Z0-9]/", ""))
  kv_name     = substr(local.kv_name_raw, 0, min(length(local.kv_name_raw), 24))
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${local.name_prefix}"
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_virtual_network" "this" {
  name                = "vnet-${local.name_prefix}"
  address_space       = var.vnet_address_space
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.common_tags
}

resource "azurerm_subnet" "connector" {
  name                 = "snet-connector"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [var.connector_subnet_prefix]
}

resource "azurerm_subnet" "origin" {
  name                 = "snet-origin"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [var.origin_subnet_prefix]
}

# NAT Gateway provides deterministic outbound egress for private-IP-only VMs
# without assigning any public IP to VMs or opening inbound ports.
resource "azurerm_public_ip" "nat" {
  name                = "pip-nat-${local.name_prefix}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.common_tags
}

resource "azurerm_nat_gateway" "this" {
  name                    = "nat-${local.name_prefix}"
  location                = azurerm_resource_group.this.location
  resource_group_name     = azurerm_resource_group.this.name
  sku_name                = "Standard"
  idle_timeout_in_minutes = 10
  tags                    = local.common_tags
}

resource "azurerm_nat_gateway_public_ip_association" "this" {
  nat_gateway_id       = azurerm_nat_gateway.this.id
  public_ip_address_id = azurerm_public_ip.nat.id
}

resource "azurerm_subnet_nat_gateway_association" "connector" {
  subnet_id      = azurerm_subnet.connector.id
  nat_gateway_id = azurerm_nat_gateway.this.id
}

# Connector NSG: Zero inbound from Internet; outbound only to Cloudflare edge & origin subnet.
resource "azurerm_network_security_group" "connector" {
  name                = "nsg-connector-${local.name_prefix}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.common_tags

  security_rule {
    name                       = "DenyAllInternetInbound"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "AllowOutboundCloudflareHTTPS"
    priority                   = 110
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = var.connector_subnet_prefix
    destination_address_prefix = "Internet"
  }

  security_rule {
    name                       = "AllowOutboundCloudflareTunnelEdge"
    priority                   = 120
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "7844"
    source_address_prefix      = var.connector_subnet_prefix
    destination_address_prefix = "Internet"
  }

  security_rule {
    name                       = "AllowOutboundToOrigin"
    priority                   = 130
    direction                  = "Outbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = [tostring(var.origin_service_port), "22", "443"]
    source_address_prefix      = var.connector_subnet_prefix
    destination_address_prefix = var.origin_subnet_prefix
  }
}

resource "azurerm_subnet_network_security_group_association" "connector" {
  subnet_id                 = azurerm_subnet.connector.id
  network_security_group_id = azurerm_network_security_group.connector.id
}

# Origin NSG: Only accepts traffic from the connector subnet; denies all direct Internet inbound.
resource "azurerm_network_security_group" "origin" {
  name                = "nsg-origin-${local.name_prefix}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.common_tags

  security_rule {
    name                       = "AllowConnectorToOriginPorts"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_ranges    = [tostring(var.origin_service_port), "22", "443"]
    source_address_prefix      = var.connector_subnet_prefix
    destination_address_prefix = var.origin_subnet_prefix
  }

  security_rule {
    name                       = "DenyAllOtherInbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "origin" {
  subnet_id                 = azurerm_subnet.origin.id
  network_security_group_id = azurerm_network_security_group.origin.id
}
