variable "resource_group_name" {
  description = "Name of the resource group"
  type        = string
}

variable "location" {
  description = "Azure region for resource deployment"
  type        = string
}

variable "name_prefix" {
  description = "Prefix for resource naming"
  type        = string
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "kubernetes_version" {
  description = "Kubernetes version for the AKS cluster"
  type        = string
  default     = "1.28"
}

variable "sku_tier" {
  description = "AKS SKU tier (Free or Standard)"
  type        = string
  default     = "Free"
}

variable "private_cluster_enabled" {
  description = "Whether to enable private cluster mode"
  type        = bool
  default     = true
}

variable "admin_group_object_ids" {
  description = "Azure AD group object IDs for cluster admin access"
  type        = list(string)
  default     = []
}

###############################################################################
# System Node Pool
###############################################################################

variable "system_pool_vm_size" {
  description = "VM size for the system node pool"
  type        = string
  default     = "Standard_D2s_v3"
}

variable "system_pool_min_count" {
  description = "Minimum node count for the system pool"
  type        = number
  default     = 1
}

variable "system_pool_max_count" {
  description = "Maximum node count for the system pool"
  type        = number
  default     = 3
}

###############################################################################
# User Node Pool
###############################################################################

variable "user_pool_enabled" {
  description = "Whether to create a user node pool"
  type        = bool
  default     = false
}

variable "user_pool_vm_size" {
  description = "VM size for the user node pool"
  type        = string
  default     = "Standard_D4s_v3"
}

variable "user_pool_min_count" {
  description = "Minimum node count for the user pool"
  type        = number
  default     = 1
}

variable "user_pool_max_count" {
  description = "Maximum node count for the user pool"
  type        = number
  default     = 5
}

###############################################################################
# GPU Node Pool
###############################################################################

variable "gpu_pool_enabled" {
  description = "Whether to create a GPU node pool for ML workloads"
  type        = bool
  default     = false
}

variable "gpu_pool_vm_size" {
  description = "VM size for the GPU node pool"
  type        = string
  default     = "Standard_NC6s_v3"
}

variable "gpu_pool_min_count" {
  description = "Minimum node count for the GPU pool"
  type        = number
  default     = 0
}

variable "gpu_pool_max_count" {
  description = "Maximum node count for the GPU pool"
  type        = number
  default     = 3
}

###############################################################################
# Networking
###############################################################################

variable "aks_subnet_id" {
  description = "ID of the subnet for AKS nodes"
  type        = string
}

variable "private_endpoint_subnet_id" {
  description = "ID of the subnet for private endpoints"
  type        = string
}

###############################################################################
# Monitoring
###############################################################################

variable "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace for AKS monitoring"
  type        = string
}

###############################################################################
# Key Vault
###############################################################################

variable "key_vault_id" {
  description = "ID of the Key Vault for AKS secrets"
  type        = string
}

variable "key_vault_secret_provider_enabled" {
  description = "Whether to enable Key Vault Secrets Provider (CSI Driver)"
  type        = bool
  default     = true
}

###############################################################################
# DNS
###############################################################################

variable "acr_private_dns_zone_id" {
  description = "ID of the ACR private DNS zone"
  type        = string
}
