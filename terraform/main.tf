###############################################################################
# Local Values
###############################################################################

locals {
  # Common naming convention: <resource_type>-<project>-<environment>
  name_prefix = "${var.project_name}-${var.environment}"

  # Common tags applied to all resources
  common_tags = merge(var.tags, {
    Environment = var.environment
    Project     = var.project_name
    ManagedBy   = "Terraform"
    Owner       = var.owner
    CreatedDate = timestamp()
  })

  # Resource group name
  resource_group_name = "rg-${local.name_prefix}"
}

###############################################################################
# Resource Group
###############################################################################

resource "azurerm_resource_group" "main" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Networking Module - Hub-Spoke Topology
###############################################################################

module "networking" {
  source = "./modules/networking"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  name_prefix         = local.name_prefix
  tags                = local.common_tags

  hub_vnet_cidr    = var.hub_vnet_cidr
  spoke_vnet_cidr  = var.spoke_vnet_cidr
  hub_subnets      = var.hub_subnets
  spoke_subnets    = var.spoke_subnets
  firewall_sku_tier = var.firewall_sku_tier
}

###############################################################################
# Monitoring Module - Log Analytics, Alerts, Dashboards
###############################################################################

module "monitoring" {
  source = "./modules/monitoring"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  name_prefix         = local.name_prefix
  tags                = local.common_tags

  log_analytics_retention_days = var.log_analytics_retention_days
  log_analytics_sku            = var.log_analytics_sku
  alert_email_receivers        = var.alert_email_receivers
  alert_webhook_receivers      = var.alert_webhook_receivers

  depends_on = [module.networking]
}

###############################################################################
# Key Vault Module - Secrets Management
###############################################################################

module "keyvault" {
  source = "./modules/keyvault"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  name_prefix         = local.name_prefix
  tags                = local.common_tags

  sku_name                         = var.keyvault_sku_name
  enabled_for_deployment           = var.keyvault_enabled_for_deployment
  enabled_for_disk_encryption      = var.keyvault_enabled_for_disk_encryption
  enabled_for_template_deployment  = var.keyvault_enabled_for_template_deployment

  private_endpoint_subnet_id       = module.networking.spoke_subnet_ids["private-endpoints"]
  private_dns_zone_id              = module.networking.keyvault_private_dns_zone_id
  log_analytics_workspace_id       = module.monitoring.log_analytics_workspace_id

  depends_on = [module.networking, module.monitoring]
}

###############################################################################
# AKS Module - Kubernetes Cluster
###############################################################################

module "aks" {
  source = "./modules/aks"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  name_prefix         = local.name_prefix
  tags                = local.common_tags

  kubernetes_version      = var.aks_kubernetes_version
  sku_tier                = var.aks_sku_tier
  private_cluster_enabled = var.aks_private_cluster_enabled
  admin_group_object_ids  = var.aks_admin_group_object_ids

  # Node pool configuration
  system_pool_vm_size  = var.aks_system_pool_vm_size
  system_pool_min_count = var.aks_system_pool_min_count
  system_pool_max_count = var.aks_system_pool_max_count

  user_pool_enabled   = var.aks_user_pool_enabled
  user_pool_vm_size   = var.aks_user_pool_vm_size
  user_pool_min_count = var.aks_user_pool_min_count
  user_pool_max_count = var.aks_user_pool_max_count

  gpu_pool_enabled   = var.aks_gpu_pool_enabled
  gpu_pool_vm_size   = var.aks_gpu_pool_vm_size
  gpu_pool_min_count = var.aks_gpu_pool_min_count
  gpu_pool_max_count = var.aks_gpu_pool_max_count

  # Network configuration
  aks_subnet_id               = module.networking.spoke_subnet_ids["aks"]
  private_endpoint_subnet_id  = module.networking.spoke_subnet_ids["private-endpoints"]

  # Monitoring
  log_analytics_workspace_id = module.monitoring.log_analytics_workspace_id

  # Key Vault
  key_vault_id        = module.keyvault.key_vault_id
  key_vault_secret_provider_enabled = true

  # DNS
  acr_private_dns_zone_id = module.networking.acr_private_dns_zone_id

  depends_on = [module.networking, module.monitoring, module.keyvault]
}

###############################################################################
# SQL Module - Azure SQL Database
###############################################################################

module "sql" {
  source = "./modules/sql"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  name_prefix         = local.name_prefix
  tags                = local.common_tags

  admin_login       = var.sql_admin_login
  database_sku      = var.sql_database_sku
  database_max_size_gb = var.sql_database_max_size_gb

  # AAD Admin
  aad_admin_login     = var.sql_aad_admin_login
  aad_admin_object_id = var.sql_aad_admin_object_id

  # Failover
  failover_enabled  = var.sql_failover_enabled
  failover_location = var.sql_failover_location

  # Retention
  short_term_retention_days  = var.sql_short_term_retention_days
  long_term_weekly_retention  = var.sql_long_term_weekly_retention
  long_term_monthly_retention = var.sql_long_term_monthly_retention
  long_term_yearly_retention  = var.sql_long_term_yearly_retention
  long_term_week_of_year      = var.sql_long_term_week_of_year

  # Network
  private_endpoint_subnet_id = module.networking.spoke_subnet_ids["database"]
  private_dns_zone_id        = module.networking.sql_private_dns_zone_id

  # Monitoring
  log_analytics_workspace_id = module.monitoring.log_analytics_workspace_id

  # Key Vault for storing admin password
  key_vault_id = module.keyvault.key_vault_id

  depends_on = [module.networking, module.monitoring, module.keyvault]
}
