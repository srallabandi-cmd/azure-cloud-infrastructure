###############################################################################
# Development Environment Configuration
###############################################################################

environment  = "dev"
location     = "eastus2"
project_name = "myproject"
owner        = "Platform Engineering"

tags = {
  CostCenter  = "dev-engineering"
  AutoShutdown = "true"
}

###############################################################################
# Networking
###############################################################################

hub_vnet_cidr   = "10.0.0.0/16"
spoke_vnet_cidr = "10.1.0.0/16"
firewall_sku_tier = "Standard"

hub_subnets = {
  AzureFirewallSubnet = {
    address_prefix = "10.0.1.0/24"
  }
  GatewaySubnet = {
    address_prefix = "10.0.2.0/24"
  }
  ManagementSubnet = {
    address_prefix = "10.0.3.0/24"
  }
}

spoke_subnets = {
  aks = {
    address_prefix = "10.1.0.0/20"
  }
  database = {
    address_prefix = "10.1.16.0/24"
  }
  private-endpoints = {
    address_prefix = "10.1.17.0/24"
  }
  app-gateway = {
    address_prefix = "10.1.18.0/24"
  }
}

###############################################################################
# AKS - Small, single node pool
###############################################################################

aks_kubernetes_version      = "1.28"
aks_sku_tier                = "Free"
aks_private_cluster_enabled = false
aks_admin_group_object_ids  = []

aks_system_pool_vm_size  = "Standard_D2s_v3"
aks_system_pool_min_count = 1
aks_system_pool_max_count = 3

aks_user_pool_enabled = false
aks_gpu_pool_enabled  = false

###############################################################################
# Azure SQL - Basic tier
###############################################################################

sql_admin_login       = "sqladmin"
sql_database_sku      = "S0"
sql_database_max_size_gb = 10
sql_failover_enabled  = false

sql_aad_admin_login     = "sql-aad-admin"
sql_aad_admin_object_id = ""

sql_short_term_retention_days   = 7
sql_long_term_weekly_retention  = "P1W"
sql_long_term_monthly_retention = "P1M"
sql_long_term_yearly_retention  = "P0D"
sql_long_term_week_of_year      = 1

###############################################################################
# Key Vault
###############################################################################

keyvault_sku_name                       = "standard"
keyvault_enabled_for_deployment         = false
keyvault_enabled_for_disk_encryption    = true
keyvault_enabled_for_template_deployment = false

###############################################################################
# Monitoring - Minimal retention
###############################################################################

log_analytics_retention_days = 30
log_analytics_sku            = "PerGB2018"

alert_email_receivers = [
  {
    name          = "Dev-Team"
    email_address = "dev-alerts@example.com"
  }
]

alert_webhook_receivers = []
