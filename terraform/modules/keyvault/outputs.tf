output "key_vault_id" {
  description = "ID of the Key Vault"
  value       = azurerm_key_vault.main.id
}

output "key_vault_uri" {
  description = "URI of the Key Vault"
  value       = azurerm_key_vault.main.vault_uri
}

output "key_vault_name" {
  description = "Name of the Key Vault"
  value       = azurerm_key_vault.main.name
}

output "key_vault_tenant_id" {
  description = "Tenant ID associated with the Key Vault"
  value       = azurerm_key_vault.main.tenant_id
}

output "sql_admin_password_secret_id" {
  description = "ID of the SQL admin password secret"
  value       = azurerm_key_vault_secret.sql_admin_password.id
}

output "sql_admin_password_secret_name" {
  description = "Name of the SQL admin password secret"
  value       = azurerm_key_vault_secret.sql_admin_password.name
}

output "sql_admin_password" {
  description = "SQL admin password value"
  value       = random_password.sql_admin.result
  sensitive   = true
}

output "tls_certificate_id" {
  description = "ID of the TLS certificate"
  value       = azurerm_key_vault_certificate.tls.id
}

output "tls_certificate_secret_id" {
  description = "Secret ID of the TLS certificate"
  value       = azurerm_key_vault_certificate.tls.secret_id
}

output "private_endpoint_ip" {
  description = "Private IP address of the Key Vault private endpoint"
  value       = azurerm_private_endpoint.keyvault.private_service_connection[0].private_ip_address
}
