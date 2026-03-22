###############################################################################
# Data Sources
###############################################################################

data "azurerm_client_config" "current" {}

###############################################################################
# Key Vault
###############################################################################

resource "azurerm_key_vault" "main" {
  name                = "kv-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = var.sku_name
  tags                = var.tags

  # Security settings
  purge_protection_enabled   = true
  soft_delete_retention_days = 90

  # RBAC authorization (recommended over access policies)
  enable_rbac_authorization = true

  # Deployment settings
  enabled_for_deployment          = var.enabled_for_deployment
  enabled_for_disk_encryption     = var.enabled_for_disk_encryption
  enabled_for_template_deployment = var.enabled_for_template_deployment

  # Network ACLs - restrict to VNet only
  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# RBAC Role Assignments
###############################################################################

# Grant current Terraform identity Key Vault Administrator
resource "azurerm_role_assignment" "terraform_admin" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}

###############################################################################
# Private Endpoint
###############################################################################

resource "azurerm_private_endpoint" "keyvault" {
  name                = "pe-kv-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  subnet_id           = var.private_endpoint_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "psc-kv-${var.name_prefix}"
    private_connection_resource_id = azurerm_key_vault.main.id
    is_manual_connection           = false
    subresource_names              = ["vault"]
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

resource "azurerm_monitor_diagnostic_setting" "keyvault" {
  name                       = "diag-kv-${var.name_prefix}"
  target_resource_id         = azurerm_key_vault.main.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "AuditEvent"
  }

  enabled_log {
    category = "AzurePolicyEvaluationDetails"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

###############################################################################
# SQL Admin Password Secret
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

resource "azurerm_key_vault_secret" "sql_admin_password" {
  name         = "sql-admin-password"
  value        = random_password.sql_admin.result
  key_vault_id = azurerm_key_vault.main.id
  tags         = var.tags

  content_type = "password"
  expiration_date = timeadd(timestamp(), "8760h") # 1 year

  lifecycle {
    ignore_changes = [
      tags["CreatedDate"],
      expiration_date,
    ]
  }

  depends_on = [azurerm_role_assignment.terraform_admin]
}

###############################################################################
# TLS Certificate (Self-signed for initial setup)
###############################################################################

resource "azurerm_key_vault_certificate" "tls" {
  name         = "tls-certificate"
  key_vault_id = azurerm_key_vault.main.id
  tags         = var.tags

  certificate_policy {
    issuer_parameters {
      name = "Self"
    }

    key_properties {
      exportable = true
      key_size   = 4096
      key_type   = "RSA"
      reuse_key  = true
    }

    lifetime_action {
      action {
        action_type = "AutoRenew"
      }

      trigger {
        days_before_expiry = 30
      }
    }

    secret_properties {
      content_type = "application/x-pkcs12"
    }

    x509_certificate_properties {
      extended_key_usage = ["1.3.6.1.5.5.7.3.1"] # Server Authentication
      key_usage = [
        "cRLSign",
        "dataEncipherment",
        "digitalSignature",
        "keyAgreement",
        "keyCertSign",
        "keyEncipherment",
      ]
      subject            = "CN=*.${var.name_prefix}.internal"
      validity_in_months = 12

      subject_alternative_names {
        dns_names = [
          "*.${var.name_prefix}.internal",
          "${var.name_prefix}.internal",
        ]
      }
    }
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }

  depends_on = [azurerm_role_assignment.terraform_admin]
}
