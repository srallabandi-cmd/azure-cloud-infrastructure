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

variable "admin_login" {
  description = "Administrator login name for the SQL server"
  type        = string
}

variable "database_sku" {
  description = "SKU name for the SQL database"
  type        = string
  default     = "S0"
}

variable "database_max_size_gb" {
  description = "Maximum size of the SQL database in GB"
  type        = number
  default     = 10
}

variable "aad_admin_login" {
  description = "Azure AD administrator login name"
  type        = string
}

variable "aad_admin_object_id" {
  description = "Azure AD object ID for the SQL administrator"
  type        = string
  default     = ""
}

variable "failover_enabled" {
  description = "Whether to enable geo-redundant failover"
  type        = bool
  default     = false
}

variable "failover_location" {
  description = "Azure region for the failover replica"
  type        = string
  default     = "westus2"
}

variable "short_term_retention_days" {
  description = "Number of days for short-term backup retention"
  type        = number
  default     = 7
}

variable "long_term_weekly_retention" {
  description = "Weekly retention policy for long-term backups"
  type        = string
  default     = "P1W"
}

variable "long_term_monthly_retention" {
  description = "Monthly retention policy for long-term backups"
  type        = string
  default     = "P1M"
}

variable "long_term_yearly_retention" {
  description = "Yearly retention policy for long-term backups"
  type        = string
  default     = "P1Y"
}

variable "long_term_week_of_year" {
  description = "Week of year for yearly backup retention"
  type        = number
  default     = 1
}

variable "threat_detection_email_addresses" {
  description = "List of email addresses for threat detection notifications"
  type        = list(string)
  default     = ["security-alerts@example.com"]
}

variable "private_endpoint_subnet_id" {
  description = "ID of the subnet for the SQL private endpoint"
  type        = string
}

variable "private_dns_zone_id" {
  description = "ID of the private DNS zone for SQL"
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "ID of the Log Analytics workspace for diagnostic settings"
  type        = string
}

variable "key_vault_id" {
  description = "ID of the Key Vault for storing secrets"
  type        = string
}
