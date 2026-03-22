###############################################################################
# Data Sources
###############################################################################

data "azurerm_client_config" "current" {}

###############################################################################
# Random Password for SQL Admin
###############################################################################

resource "random_password" "sql_admin" {
  length           = 32
  special          = true
  upper            = true
  lower            = true
  numeric          = true
  min_special      = 4
  min_upper        = 4
  min_lower        = 4
  min_numeric      = 4
  override_special = "!@#$%&*()-_=+[]{}|:,.<>?"
}

###############################################################################
# Store SQL Admin Password in Key Vault
###############################################################################

resource "azurerm_key_vault_secret" "sql_connection_string" {
  name         = "sql-connection-string"
  value        = "Server=tcp:${azurerm_mssql_server.primary.fully_qualified_domain_name},1433;Initial Catalog=${azurerm_mssql_database.main.name};Persist Security Info=False;User ID=${var.admin_login};Password=${random_password.sql_admin.result};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
  key_vault_id = var.key_vault_id

  content_type = "connection-string"

  lifecycle {
    ignore_changes = [value]
  }
}

###############################################################################
# Primary SQL Server
###############################################################################

resource "azurerm_mssql_server" "primary" {
  name                         = "sql-${var.name_prefix}"
  resource_group_name          = var.resource_group_name
  location                     = var.location
  version                      = "12.0"
  administrator_login          = var.admin_login
  administrator_login_password = random_password.sql_admin.result
  minimum_tls_version          = "1.2"
  tags                         = var.tags

  # Azure AD Administrator
  azuread_administrator {
    login_username = var.aad_admin_login
    object_id      = var.aad_admin_object_id != "" ? var.aad_admin_object_id : data.azurerm_client_config.current.object_id
  }

  # Public network access disabled for security
  public_network_access_enabled = false

  identity {
    type = "SystemAssigned"
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Secondary SQL Server (for failover)
###############################################################################

resource "azurerm_mssql_server" "secondary" {
  count = var.failover_enabled ? 1 : 0

  name                         = "sql-${var.name_prefix}-secondary"
  resource_group_name          = var.resource_group_name
  location                     = var.failover_location
  version                      = "12.0"
  administrator_login          = var.admin_login
  administrator_login_password = random_password.sql_admin.result
  minimum_tls_version          = "1.2"
  tags                         = var.tags

  azuread_administrator {
    login_username = var.aad_admin_login
    object_id      = var.aad_admin_object_id != "" ? var.aad_admin_object_id : data.azurerm_client_config.current.object_id
  }

  public_network_access_enabled = false

  identity {
    type = "SystemAssigned"
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# SQL Database
###############################################################################

resource "azurerm_mssql_database" "main" {
  name      = "db-${var.name_prefix}"
  server_id = azurerm_mssql_server.primary.id
  sku_name  = var.database_sku
  tags      = var.tags

  max_size_gb = var.database_max_size_gb
  collation   = "SQL_Latin1_General_CP1_CI_AS"

  # Zone redundancy for high availability
  zone_redundant = var.failover_enabled

  # Read scale for Premium/Business Critical tiers
  read_scale = contains(["P1", "P2", "P4", "P6", "P11", "P15"], var.database_sku) ? true : false

  # Short-term backup retention
  short_term_retention_policy {
    retention_days           = var.short_term_retention_days
    backup_interval_in_hours = 12
  }

  # Long-term backup retention
  long_term_retention_policy {
    weekly_retention  = var.long_term_weekly_retention
    monthly_retention = var.long_term_monthly_retention
    yearly_retention  = var.long_term_yearly_retention
    week_of_year      = var.long_term_week_of_year
  }

  # Threat detection
  threat_detection_policy {
    state                      = "Enabled"
    email_addresses            = var.threat_detection_email_addresses
    retention_days             = 30
    disabled_alerts            = []
    email_account_admins       = "Enabled"
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
    prevent_destroy = false
  }
}

###############################################################################
# Failover Group
###############################################################################

resource "azurerm_mssql_failover_group" "main" {
  count = var.failover_enabled ? 1 : 0

  name      = "fg-${var.name_prefix}"
  server_id = azurerm_mssql_server.primary.id
  databases = [azurerm_mssql_database.main.id]
  tags      = var.tags

  partner_server {
    id = azurerm_mssql_server.secondary[0].id
  }

  read_write_endpoint_failover_policy {
    mode          = "Automatic"
    grace_minutes = 60
  }

  readonly_endpoint_failover_policy_enabled = true

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Transparent Data Encryption
###############################################################################

resource "azurerm_mssql_server_transparent_data_encryption" "primary" {
  server_id = azurerm_mssql_server.primary.id
}

resource "azurerm_mssql_server_transparent_data_encryption" "secondary" {
  count     = var.failover_enabled ? 1 : 0
  server_id = azurerm_mssql_server.secondary[0].id
}

###############################################################################
# Firewall Rules
###############################################################################

# Allow Azure services to access SQL Server
resource "azurerm_mssql_firewall_rule" "allow_azure_services" {
  name             = "AllowAzureServices"
  server_id        = azurerm_mssql_server.primary.id
  start_ip_address = "0.0.0.0"
  end_ip_address   = "0.0.0.0"
}

###############################################################################
# Private Endpoint
###############################################################################

resource "azurerm_private_endpoint" "sql" {
  name                = "pe-sql-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  subnet_id           = var.private_endpoint_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "psc-sql-${var.name_prefix}"
    private_connection_resource_id = azurerm_mssql_server.primary.id
    is_manual_connection           = false
    subresource_names              = ["sqlServer"]
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [var.private_dns_zone_id]
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Diagnostic Settings
###############################################################################

resource "azurerm_monitor_diagnostic_setting" "sql_server" {
  name                       = "diag-sql-${var.name_prefix}"
  target_resource_id         = azurerm_mssql_database.main.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "SQLInsights"
  }

  enabled_log {
    category = "AutomaticTuning"
  }

  enabled_log {
    category = "QueryStoreRuntimeStatistics"
  }

  enabled_log {
    category = "QueryStoreWaitStatistics"
  }

  enabled_log {
    category = "Errors"
  }

  enabled_log {
    category = "DatabaseWaitStatistics"
  }

  enabled_log {
    category = "Timeouts"
  }

  enabled_log {
    category = "Blocks"
  }

  enabled_log {
    category = "Deadlocks"
  }

  metric {
    category = "Basic"
    enabled  = true
  }

  metric {
    category = "InstanceAndAppAdvanced"
    enabled  = true
  }

  metric {
    category = "WorkloadManagement"
    enabled  = true
  }
}

###############################################################################
# Auditing Policy
###############################################################################

resource "azurerm_mssql_server_extended_auditing_policy" "primary" {
  server_id                               = azurerm_mssql_server.primary.id
  log_monitoring_enabled                  = true
  storage_endpoint                        = null
  retention_in_days                       = 0 # Use Log Analytics retention instead
}

resource "azurerm_mssql_database_extended_auditing_policy" "main" {
  database_id            = azurerm_mssql_database.main.id
  log_monitoring_enabled = true
  retention_in_days      = 0 # Use Log Analytics retention instead
}
