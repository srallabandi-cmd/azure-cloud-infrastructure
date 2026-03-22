###############################################################################
# General Configuration
###############################################################################

variable "environment" {
  description = "The deployment environment (dev, staging, prod)"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "location" {
  description = "Azure region for resource deployment"
  type        = string
  default     = "eastus2"

  validation {
    condition     = can(regex("^[a-z]+[a-z0-9]*$", var.location))
    error_message = "Location must be a valid Azure region identifier."
  }
}

variable "project_name" {
  description = "Name of the project, used in resource naming conventions"
  type        = string
  default     = "myproject"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,20}$", var.project_name))
    error_message = "Project name must start with a letter, contain only lowercase alphanumeric characters and hyphens, and be 2-21 characters long."
  }
}

variable "tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default     = {}
}

variable "owner" {
  description = "Owner of the infrastructure resources"
  type        = string
  default     = "Platform Engineering"
}

###############################################################################
# Networking Configuration
###############################################################################

variable "hub_vnet_cidr" {
  description = "CIDR address space for the hub virtual network"
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.hub_vnet_cidr, 0))
    error_message = "Hub VNet CIDR must be a valid IPv4 CIDR block."
  }
}

variable "spoke_vnet_cidr" {
  description = "CIDR address space for the spoke virtual network"
  type        = string
  default     = "10.1.0.0/16"

  validation {
    condition     = can(cidrhost(var.spoke_vnet_cidr, 0))
    error_message = "Spoke VNet CIDR must be a valid IPv4 CIDR block."
  }
}

variable "hub_subnets" {
  description = "Subnet configuration for the hub virtual network"
  type = map(object({
    address_prefix = string
  }))
  default = {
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
}

variable "spoke_subnets" {
  description = "Subnet configuration for the spoke virtual network"
  type = map(object({
    address_prefix = string
  }))
  default = {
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
}

variable "firewall_sku_tier" {
  description = "SKU tier for Azure Firewall (Standard or Premium)"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "Premium"], var.firewall_sku_tier)
    error_message = "Firewall SKU tier must be Standard or Premium."
  }
}

###############################################################################
# AKS Configuration
###############################################################################

variable "aks_kubernetes_version" {
  description = "Kubernetes version for the AKS cluster"
  type        = string
  default     = "1.28"
}

variable "aks_system_pool_vm_size" {
  description = "VM size for AKS system node pool"
  type        = string
  default     = "Standard_D2s_v3"
}

variable "aks_system_pool_min_count" {
  description = "Minimum number of nodes in the AKS system node pool"
  type        = number
  default     = 1

  validation {
    condition     = var.aks_system_pool_min_count >= 1 && var.aks_system_pool_min_count <= 100
    error_message = "System pool minimum count must be between 1 and 100."
  }
}

variable "aks_system_pool_max_count" {
  description = "Maximum number of nodes in the AKS system node pool"
  type        = number
  default     = 3

  validation {
    condition     = var.aks_system_pool_max_count >= 1 && var.aks_system_pool_max_count <= 100
    error_message = "System pool maximum count must be between 1 and 100."
  }
}

variable "aks_user_pool_enabled" {
  description = "Whether to create a user node pool for general workloads"
  type        = bool
  default     = false
}

variable "aks_user_pool_vm_size" {
  description = "VM size for AKS user (workload) node pool"
  type        = string
  default     = "Standard_D4s_v3"
}

variable "aks_user_pool_min_count" {
  description = "Minimum number of nodes in the AKS user node pool"
  type        = number
  default     = 1
}

variable "aks_user_pool_max_count" {
  description = "Maximum number of nodes in the AKS user node pool"
  type        = number
  default     = 5
}

variable "aks_gpu_pool_enabled" {
  description = "Whether to create a GPU node pool for ML workloads"
  type        = bool
  default     = false
}

variable "aks_gpu_pool_vm_size" {
  description = "VM size for AKS GPU node pool"
  type        = string
  default     = "Standard_NC6s_v3"
}

variable "aks_gpu_pool_min_count" {
  description = "Minimum number of nodes in the AKS GPU node pool"
  type        = number
  default     = 0
}

variable "aks_gpu_pool_max_count" {
  description = "Maximum number of nodes in the AKS GPU node pool"
  type        = number
  default     = 3
}

variable "aks_private_cluster_enabled" {
  description = "Whether to enable private cluster mode for AKS"
  type        = bool
  default     = true
}

variable "aks_sku_tier" {
  description = "AKS SKU tier (Free or Standard)"
  type        = string
  default     = "Free"

  validation {
    condition     = contains(["Free", "Standard"], var.aks_sku_tier)
    error_message = "AKS SKU tier must be Free or Standard."
  }
}

variable "aks_admin_group_object_ids" {
  description = "List of Azure AD group object IDs that will have admin access to the AKS cluster"
  type        = list(string)
  default     = []
}

###############################################################################
# Azure SQL Configuration
###############################################################################

variable "sql_admin_login" {
  description = "Administrator login name for the SQL server"
  type        = string
  default     = "sqladmin"

  validation {
    condition     = length(var.sql_admin_login) >= 1 && !contains(["admin", "administrator", "sa", "root", "dbmanager", "loginmanager", "dbo", "guest", "public"], lower(var.sql_admin_login))
    error_message = "SQL admin login must not be a reserved name."
  }
}

variable "sql_database_sku" {
  description = "SKU name for the SQL database (e.g., S0, S1, P1, GP_Gen5_2)"
  type        = string
  default     = "S0"
}

variable "sql_database_max_size_gb" {
  description = "Maximum size of the SQL database in gigabytes"
  type        = number
  default     = 10

  validation {
    condition     = var.sql_database_max_size_gb >= 1 && var.sql_database_max_size_gb <= 4096
    error_message = "SQL database max size must be between 1 and 4096 GB."
  }
}

variable "sql_failover_enabled" {
  description = "Whether to enable geo-redundant failover for SQL"
  type        = bool
  default     = false
}

variable "sql_failover_location" {
  description = "Azure region for the SQL failover replica"
  type        = string
  default     = "westus2"
}

variable "sql_aad_admin_login" {
  description = "Azure AD administrator login name for SQL server"
  type        = string
  default     = "sql-aad-admin"
}

variable "sql_aad_admin_object_id" {
  description = "Azure AD object ID for the SQL server administrator"
  type        = string
  default     = ""
}

variable "sql_short_term_retention_days" {
  description = "Number of days for short-term backup retention"
  type        = number
  default     = 7

  validation {
    condition     = var.sql_short_term_retention_days >= 1 && var.sql_short_term_retention_days <= 35
    error_message = "Short-term retention must be between 1 and 35 days."
  }
}

variable "sql_long_term_weekly_retention" {
  description = "Weekly retention policy for long-term backups (ISO 8601 duration)"
  type        = string
  default     = "P1W"
}

variable "sql_long_term_monthly_retention" {
  description = "Monthly retention policy for long-term backups (ISO 8601 duration)"
  type        = string
  default     = "P1M"
}

variable "sql_long_term_yearly_retention" {
  description = "Yearly retention policy for long-term backups (ISO 8601 duration)"
  type        = string
  default     = "P1Y"
}

variable "sql_long_term_week_of_year" {
  description = "Week of the year for yearly backup retention"
  type        = number
  default     = 1
}

###############################################################################
# Key Vault Configuration
###############################################################################

variable "keyvault_sku_name" {
  description = "SKU name for Key Vault (standard or premium)"
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["standard", "premium"], var.keyvault_sku_name)
    error_message = "Key Vault SKU must be standard or premium."
  }
}

variable "keyvault_enabled_for_deployment" {
  description = "Whether to allow VMs to retrieve certificates from Key Vault"
  type        = bool
  default     = false
}

variable "keyvault_enabled_for_disk_encryption" {
  description = "Whether to allow disk encryption to retrieve secrets from Key Vault"
  type        = bool
  default     = true
}

variable "keyvault_enabled_for_template_deployment" {
  description = "Whether to allow ARM templates to retrieve secrets from Key Vault"
  type        = bool
  default     = false
}

###############################################################################
# Monitoring Configuration
###############################################################################

variable "log_analytics_retention_days" {
  description = "Number of days to retain data in Log Analytics workspace"
  type        = number
  default     = 30

  validation {
    condition     = var.log_analytics_retention_days >= 30 && var.log_analytics_retention_days <= 730
    error_message = "Log Analytics retention must be between 30 and 730 days."
  }
}

variable "log_analytics_sku" {
  description = "SKU for the Log Analytics workspace"
  type        = string
  default     = "PerGB2018"
}

variable "alert_email_receivers" {
  description = "List of email addresses for alert notifications"
  type = list(object({
    name          = string
    email_address = string
  }))
  default = [{
    name          = "Platform-Engineering"
    email_address = "platform-alerts@example.com"
  }]
}

variable "alert_webhook_receivers" {
  description = "List of webhook URLs for alert notifications"
  type = list(object({
    name        = string
    service_uri = string
  }))
  default = []
}
