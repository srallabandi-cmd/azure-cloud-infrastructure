###############################################################################
# Production Environment Configuration
###############################################################################

environment  = "prod"
location     = "eastus2"
project_name = "myproject"
owner        = "Platform Engineering"

tags = {
  CostCenter  = "prod-infrastructure"
  Compliance  = "SOC2"
  DataClass   = "confidential"
}

###############################################################################
# Networking
###############################################################################

hub_vnet_cidr   = "10.0.0.0/16"
spoke_vnet_cidr = "10.1.0.0/16"
firewall_sku_tier = "Premium"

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
# AKS - Large, three node pools with HA
###############################################################################

aks_kubernetes_version      = "1.28"
aks_sku_tier                = "Standard"
aks_private_cluster_enabled = true
aks_admin_group_object_ids  = []

aks_system_pool_vm_size  = "Standard_D8s_v3"
aks_system_pool_min_count = 3
aks_system_pool_max_count = 10

aks_user_pool_enabled   = true
aks_user_pool_vm_size   = "Standard_D8s_v3"
aks_user_pool_min_count = 3
aks_user_pool_max_count = 20

aks_gpu_pool_enabled   = true
aks_gpu_pool_vm_size   = "Standard_NC6s_v3"
aks_gpu_pool_min_count = 0
aks_gpu_pool_max_count = 5

###############################################################################
# Azure SQL - Premium tier with geo-redundant failover
###############################################################################

sql_admin_login       = "sqladmin"
sql_database_sku      = "P2"
sql_database_max_size_gb = 500
sql_failover_enabled  = true
sql_failover_location = "westus2"

sql_aad_admin_login     = "sql-aad-admin"
sql_aad_admin_object_id = ""

sql_short_term_retention_days   = 35
sql_long_term_weekly_retention  = "P5W"
sql_long_term_monthly_retention = "P12M"
sql_long_term_yearly_retention  = "P5Y"
sql_long_term_week_of_year      = 1

###############################################################################
# Key Vault - Premium with HSM
###############################################################################

keyvault_sku_name                       = "premium"
keyvault_enabled_for_deployment         = false
keyvault_enabled_for_disk_encryption    = true
keyvault_enabled_for_template_deployment = false

###############################################################################
# Monitoring - Maximum retention
###############################################################################

log_analytics_retention_days = 90
log_analytics_sku            = "PerGB2018"

alert_email_receivers = [
  {
    name          = "Platform-Engineering"
    email_address = "platform-alerts@example.com"
  },
  {
    name          = "SRE-Team"
    email_address = "sre-oncall@example.com"
  },
  {
    name          = "Security-Team"
    email_address = "security-alerts@example.com"
  }
]

alert_webhook_receivers = [
  {
    name        = "PagerDuty"
    service_uri = "https://events.pagerduty.com/integration/placeholder/enqueue"
  },
  {
    name        = "Slack-Alerts"
    service_uri = "https://hooks.slack.com/services/placeholder/webhook"
  }
]
