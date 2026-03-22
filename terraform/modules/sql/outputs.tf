output "server_id" {
  description = "ID of the primary SQL server"
  value       = azurerm_mssql_server.primary.id
}

output "server_name" {
  description = "Name of the primary SQL server"
  value       = azurerm_mssql_server.primary.name
}

output "server_fqdn" {
  description = "Fully qualified domain name of the primary SQL server"
  value       = azurerm_mssql_server.primary.fully_qualified_domain_name
}

output "database_id" {
  description = "ID of the SQL database"
  value       = azurerm_mssql_database.main.id
}

output "database_name" {
  description = "Name of the SQL database"
  value       = azurerm_mssql_database.main.name
}

output "secondary_server_id" {
  description = "ID of the secondary SQL server (if failover is enabled)"
  value       = var.failover_enabled ? azurerm_mssql_server.secondary[0].id : null
}

output "secondary_server_fqdn" {
  description = "FQDN of the secondary SQL server (if failover is enabled)"
  value       = var.failover_enabled ? azurerm_mssql_server.secondary[0].fully_qualified_domain_name : null
}

output "failover_group_id" {
  description = "ID of the failover group (if enabled)"
  value       = var.failover_enabled ? azurerm_mssql_failover_group.main[0].id : null
}

output "failover_group_name" {
  description = "Name of the failover group (if enabled)"
  value       = var.failover_enabled ? azurerm_mssql_failover_group.main[0].name : null
}

output "connection_string_secret_name" {
  description = "Name of the Key Vault secret containing the SQL connection string"
  value       = azurerm_key_vault_secret.sql_connection_string.name
}

output "primary_identity_principal_id" {
  description = "Principal ID of the primary SQL server managed identity"
  value       = azurerm_mssql_server.primary.identity[0].principal_id
}

output "private_endpoint_ip" {
  description = "Private IP address of the SQL private endpoint"
  value       = azurerm_private_endpoint.sql.private_service_connection[0].private_ip_address
}
