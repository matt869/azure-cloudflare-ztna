output "resource_group_name" {
  description = "Name of the Azure resource group."
  value       = azurerm_resource_group.this.name
}

output "vnet_id" {
  description = "ID of the private ZTNA virtual network."
  value       = azurerm_virtual_network.this.id
}

output "connector_subnet_id" {
  description = "ID of the cloudflared connector subnet."
  value       = azurerm_subnet.connector.id
}

output "origin_subnet_id" {
  description = "ID of the private origin subnet."
  value       = azurerm_subnet.origin.id
}

output "origin_private_ip" {
  description = "Private IP address of the origin application VM."
  value       = azurerm_network_interface.origin.private_ip_address
}

output "connector_private_ips" {
  description = "Private IP addresses of the cloudflared connector VMs."
  value       = azurerm_network_interface.connector[*].private_ip_address
}

output "connector_vm_ids" {
  description = "Resource IDs of the cloudflared connector VMs."
  value       = azurerm_linux_virtual_machine.connector[*].id
}

output "origin_vm_id" {
  description = "Resource ID of the origin application VM."
  value       = azurerm_linux_virtual_machine.origin.id
}

output "key_vault_id" {
  description = "Resource ID of the Azure Key Vault storing tunnel credentials."
  value       = azurerm_key_vault.this.id
}

output "key_vault_name" {
  description = "Name of the Azure Key Vault."
  value       = azurerm_key_vault.this.name
}

output "generated_ssh_private_key" {
  description = "Generated ED25519 private key when ssh_public_key was omitted."
  value       = length(tls_private_key.generated_ssh) > 0 ? tls_private_key.generated_ssh[0].private_key_openssh : null
  sensitive   = true
}
