###############################################################################
# Staging Environment Configuration
###############################################################################

environment  = "staging"
location     = "eastus2"
project_name = "myproject"
owner        = "Platform Engineering"

tags = {
  CostCenter = "staging-engineering"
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
# AKS - Medium, two node pools
###############################################################################

aks_kubernetes_version      = "1.28"
aks_sku_tier                = "Standard"
aks_private_cluster_enabled = true
aks_admin_group_object_ids  = []

aks_system_pool_vm_size  = "Standard_D4s_v3"
aks_system_pool_min_count = 2
aks_system_pool_max_count = 5

aks_user_pool_enabled   = true
aks_user_pool_vm_size   = "Standard_D4s_v3"
aks_user_pool_min_count = 1
aks_user_pool_max_count = 5

aks_gpu_pool_enabled = false

###############################################################################
# Azure SQL - Standard tier
###############################################################################

sql_admin_login       = "sqladmin"
sql_database_sku      = "S2"
sql_database_max_size_gb = 50
sql_failover_enabled  = false

sql_aad_admin_login     = "sql-aad-admin"
sql_aad_admin_object_id = ""

sql_short_term_retention_days   = 14
sql_long_term_weekly_retention  = "P4W"
sql_long_term_monthly_retention = "P3M"
sql_long_term_yearly_retention  = "P1Y"
sql_long_term_week_of_year      = 1

###############################################################################
# Key Vault
###############################################################################

keyvault_sku_name                       = "standard"
keyvault_enabled_for_deployment         = false
keyvault_enabled_for_disk_encryption    = true
keyvault_enabled_for_template_deployment = false

###############################################################################
# Monitoring - Medium retention
###############################################################################

log_analytics_retention_days = 60
log_analytics_sku            = "PerGB2018"

alert_email_receivers = [
  {
    name          = "Staging-Team"
    email_address = "staging-alerts@example.com"
  },
  {
    name          = "Platform-Engineering"
    email_address = "platform-alerts@example.com"
  }
]

alert_webhook_receivers = []
