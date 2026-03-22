###############################################################################
# Resource Group Outputs
###############################################################################

output "resource_group_name" {
  description = "Name of the main resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "ID of the main resource group"
  value       = azurerm_resource_group.main.id
}

output "resource_group_location" {
  description = "Location of the main resource group"
  value       = azurerm_resource_group.main.location
}

###############################################################################
# Networking Outputs
###############################################################################

output "hub_vnet_id" {
  description = "ID of the hub virtual network"
  value       = module.networking.hub_vnet_id
}

output "hub_vnet_name" {
  description = "Name of the hub virtual network"
  value       = module.networking.hub_vnet_name
}

output "spoke_vnet_id" {
  description = "ID of the spoke virtual network"
  value       = module.networking.spoke_vnet_id
}

output "spoke_vnet_name" {
  description = "Name of the spoke virtual network"
  value       = module.networking.spoke_vnet_name
}

output "spoke_subnet_ids" {
  description = "Map of spoke subnet names to their IDs"
  value       = module.networking.spoke_subnet_ids
}

output "firewall_private_ip" {
  description = "Private IP address of the Azure Firewall"
  value       = module.networking.firewall_private_ip
}

output "firewall_public_ip" {
  description = "Public IP address of the Azure Firewall"
  value       = module.networking.firewall_public_ip
}

###############################################################################
# AKS Outputs
###############################################################################

output "aks_cluster_name" {
  description = "Name of the AKS cluster"
  value       = module.aks.cluster_name
}

output "aks_cluster_id" {
  description = "ID of the AKS cluster"
  value       = module.aks.cluster_id
}

output "aks_cluster_fqdn" {
  description = "FQDN of the AKS cluster"
  value       = module.aks.cluster_fqdn
}

output "aks_kubeconfig_command" {
  description = "Azure CLI command to get AKS credentials"
  value       = "az aks get-credentials --resource-group ${azurerm_resource_group.main.name} --name ${module.aks.cluster_name}"
}

output "aks_kubelet_identity_object_id" {
  description = "Object ID of the AKS kubelet managed identity"
  value       = module.aks.kubelet_identity_object_id
}

output "aks_oidc_issuer_url" {
  description = "OIDC issuer URL of the AKS cluster for workload identity"
  value       = module.aks.oidc_issuer_url
}

output "acr_login_server" {
  description = "Login server URL for the Azure Container Registry"
  value       = module.aks.acr_login_server
}

output "acr_id" {
  description = "ID of the Azure Container Registry"
  value       = module.aks.acr_id
}

###############################################################################
# Key Vault Outputs
###############################################################################

output "key_vault_id" {
  description = "ID of the Azure Key Vault"
  value       = module.keyvault.key_vault_id
}

output "key_vault_uri" {
  description = "URI of the Azure Key Vault"
  value       = module.keyvault.key_vault_uri
}

output "key_vault_name" {
  description = "Name of the Azure Key Vault"
  value       = module.keyvault.key_vault_name
}

###############################################################################
# SQL Outputs
###############################################################################

output "sql_server_fqdn" {
  description = "Fully qualified domain name of the primary SQL server"
  value       = module.sql.server_fqdn
}

output "sql_server_id" {
  description = "ID of the primary SQL server"
  value       = module.sql.server_id
}

output "sql_database_name" {
  description = "Name of the SQL database"
  value       = module.sql.database_name
}

output "sql_database_id" {
  description = "ID of the SQL database"
  value       = module.sql.database_id
}

output "sql_failover_group_id" {
  description = "ID of the SQL failover group (if enabled)"
  value       = module.sql.failover_group_id
}

output "sql_connection_string_keyvault_secret" {
  description = "Name of the Key Vault secret containing the SQL connection string"
  value       = module.sql.connection_string_secret_name
}

###############################################################################
# Monitoring Outputs
###############################################################################

output "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace"
  value       = module.monitoring.log_analytics_workspace_id
}

output "log_analytics_workspace_name" {
  description = "Name of the Log Analytics workspace"
  value       = module.monitoring.log_analytics_workspace_name
}

output "application_insights_connection_string" {
  description = "Connection string for Application Insights"
  value       = module.monitoring.application_insights_connection_string
  sensitive   = true
}

output "application_insights_instrumentation_key" {
  description = "Instrumentation key for Application Insights"
  value       = module.monitoring.application_insights_instrumentation_key
  sensitive   = true
}
