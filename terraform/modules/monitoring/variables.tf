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

variable "log_analytics_sku" {
  description = "SKU for the Log Analytics workspace"
  type        = string
  default     = "PerGB2018"
}

variable "log_analytics_retention_days" {
  description = "Number of days to retain data in Log Analytics"
  type        = number
  default     = 30
}

variable "daily_quota_gb" {
  description = "Daily data ingestion quota in GB (-1 for unlimited)"
  type        = number
  default     = -1
}

variable "alert_email_receivers" {
  description = "List of email receivers for alert notifications"
  type = list(object({
    name          = string
    email_address = string
  }))
  default = []
}

variable "alert_webhook_receivers" {
  description = "List of webhook receivers for alert notifications"
  type = list(object({
    name        = string
    service_uri = string
  }))
  default = []
}

variable "aks_cluster_id" {
  description = "ID of the AKS cluster for monitoring (empty string to skip AKS alerts)"
  type        = string
  default     = ""
}

variable "sql_database_id" {
  description = "ID of the SQL database for monitoring (empty string to skip SQL alerts)"
  type        = string
  default     = ""
}
