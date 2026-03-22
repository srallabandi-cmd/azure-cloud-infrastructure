###############################################################################
# Data Sources
###############################################################################

data "azurerm_client_config" "current" {}

data "azurerm_resource_group" "main" {
  name = var.resource_group_name
}

###############################################################################
# User-Assigned Managed Identity for AKS
###############################################################################

resource "azurerm_user_assigned_identity" "aks" {
  name                = "id-aks-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# Grant the AKS identity Network Contributor on the resource group for CNI
resource "azurerm_role_assignment" "aks_network_contributor" {
  scope                = data.azurerm_resource_group.main.id
  role_definition_name = "Network Contributor"
  principal_id         = azurerm_user_assigned_identity.aks.principal_id
}

###############################################################################
# AKS Cluster
###############################################################################

resource "azurerm_kubernetes_cluster" "main" {
  name                = "aks-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  dns_prefix          = "aks-${var.name_prefix}"
  kubernetes_version  = var.kubernetes_version
  sku_tier            = var.sku_tier
  tags                = var.tags

  # Private cluster configuration
  private_cluster_enabled             = var.private_cluster_enabled
  private_cluster_public_fqdn_enabled = var.private_cluster_enabled ? true : false

  # Managed identity
  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.aks.id]
  }

  # System node pool
  default_node_pool {
    name                         = "system"
    vm_size                      = var.system_pool_vm_size
    min_count                    = var.system_pool_min_count
    max_count                    = var.system_pool_max_count
    enable_auto_scaling          = true
    os_disk_size_gb              = 128
    os_disk_type                 = "Managed"
    os_sku                       = "Ubuntu"
    vnet_subnet_id               = var.aks_subnet_id
    max_pods                     = 50
    zones                        = ["1", "2", "3"]
    temporary_name_for_rotation  = "systemtmp"
    only_critical_addons_enabled = true

    node_labels = {
      "nodepool-type" = "system"
      "environment"   = var.name_prefix
    }

    upgrade_settings {
      max_surge = "10%"
    }
  }

  # Azure AD RBAC integration
  azure_active_directory_role_based_access_control {
    managed                = true
    azure_rbac_enabled     = true
    admin_group_object_ids = var.admin_group_object_ids
  }

  # Network profile - Azure CNI with Calico
  network_profile {
    network_plugin    = "azure"
    network_policy    = "calico"
    load_balancer_sku = "standard"
    outbound_type     = var.private_cluster_enabled ? "userDefinedRouting" : "loadBalancer"
    service_cidr      = "172.16.0.0/16"
    dns_service_ip    = "172.16.0.10"
  }

  # OMS Agent for monitoring
  oms_agent {
    log_analytics_workspace_id      = var.log_analytics_workspace_id
    msi_auth_for_monitoring_enabled = true
  }

  # Key Vault Secrets Provider
  dynamic "key_vault_secrets_provider" {
    for_each = var.key_vault_secret_provider_enabled ? [1] : []
    content {
      secret_rotation_enabled  = true
      secret_rotation_interval = "2m"
    }
  }

  # Workload Identity
  workload_identity_enabled = true
  oidc_issuer_enabled       = true

  # Auto-scaler profile
  auto_scaler_profile {
    balance_similar_node_groups      = true
    expander                         = "random"
    max_graceful_termination_sec     = 600
    max_node_provisioning_time       = "15m"
    max_unready_nodes                = 3
    max_unready_percentage           = 45
    new_pod_scale_up_delay           = "10s"
    scale_down_delay_after_add       = "10m"
    scale_down_delay_after_delete    = "10s"
    scale_down_delay_after_failure   = "3m"
    scan_interval                    = "10s"
    scale_down_unneeded              = "10m"
    scale_down_unready               = "20m"
    scale_down_utilization_threshold = 0.5
    empty_bulk_delete_max            = 10
    skip_nodes_with_local_storage    = true
    skip_nodes_with_system_pods      = true
  }

  # Maintenance window - weekdays during off-peak hours
  maintenance_window {
    allowed {
      day   = "Tuesday"
      hours = [1, 2, 3, 4]
    }
    allowed {
      day   = "Wednesday"
      hours = [1, 2, 3, 4]
    }
  }

  # Microsoft Defender
  microsoft_defender {
    log_analytics_workspace_id = var.log_analytics_workspace_id
  }

  lifecycle {
    ignore_changes = [
      tags["CreatedDate"],
      default_node_pool[0].node_count,
    ]
  }

  depends_on = [
    azurerm_role_assignment.aks_network_contributor,
  ]
}

###############################################################################
# Additional Node Pools
###############################################################################

# User node pool for general workloads
resource "azurerm_kubernetes_cluster_node_pool" "user" {
  count = var.user_pool_enabled ? 1 : 0

  name                  = "user"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = var.user_pool_vm_size
  min_count             = var.user_pool_min_count
  max_count             = var.user_pool_max_count
  enable_auto_scaling   = true
  os_disk_size_gb       = 256
  os_disk_type          = "Managed"
  os_sku                = "Ubuntu"
  vnet_subnet_id        = var.aks_subnet_id
  max_pods              = 50
  zones                 = ["1", "2", "3"]
  mode                  = "User"
  tags                  = var.tags

  node_labels = {
    "nodepool-type" = "user"
    "workload-type" = "general"
    "environment"   = var.name_prefix
  }

  upgrade_settings {
    max_surge = "10%"
  }

  lifecycle {
    ignore_changes = [
      tags["CreatedDate"],
      node_count,
    ]
  }
}

# GPU node pool for ML workloads
resource "azurerm_kubernetes_cluster_node_pool" "gpu" {
  count = var.gpu_pool_enabled ? 1 : 0

  name                  = "gpu"
  kubernetes_cluster_id = azurerm_kubernetes_cluster.main.id
  vm_size               = var.gpu_pool_vm_size
  min_count             = var.gpu_pool_min_count
  max_count             = var.gpu_pool_max_count
  enable_auto_scaling   = true
  os_disk_size_gb       = 256
  os_disk_type          = "Managed"
  os_sku                = "Ubuntu"
  vnet_subnet_id        = var.aks_subnet_id
  max_pods              = 30
  zones                 = ["1", "2", "3"]
  mode                  = "User"
  tags                  = var.tags

  node_labels = {
    "nodepool-type"          = "gpu"
    "workload-type"          = "ml"
    "environment"            = var.name_prefix
    "accelerator"            = "nvidia"
  }

  node_taints = [
    "nvidia.com/gpu=present:NoSchedule",
    "workload-type=ml:NoSchedule",
  ]

  upgrade_settings {
    max_surge = "33%"
  }

  lifecycle {
    ignore_changes = [
      tags["CreatedDate"],
      node_count,
    ]
  }
}

###############################################################################
# Azure Container Registry
###############################################################################

resource "azurerm_container_registry" "main" {
  name                = replace("acr${var.name_prefix}", "-", "")
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = "Premium"
  admin_enabled       = false
  tags                = var.tags

  # Enable content trust for image signing
  trust_policy {
    enabled = true
  }

  # Retention policy for untagged manifests
  retention_policy {
    days    = 30
    enabled = true
  }

  # Geo-replication is available with Premium SKU
  georeplications {
    location                = "westus2"
    zone_redundancy_enabled = true
    tags                    = var.tags
  }

  # Network rules
  network_rule_set {
    default_action = "Deny"
  }

  # Encryption at rest with customer-managed key (optional)
  public_network_access_enabled = false
  zone_redundancy_enabled       = true

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

# Private endpoint for ACR
resource "azurerm_private_endpoint" "acr" {
  name                = "pe-acr-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  subnet_id           = var.private_endpoint_subnet_id
  tags                = var.tags

  private_service_connection {
    name                           = "psc-acr-${var.name_prefix}"
    private_connection_resource_id = azurerm_container_registry.main.id
    is_manual_connection           = false
    subresource_names              = ["registry"]
  }

  private_dns_zone_group {
    name                 = "default"
    private_dns_zone_ids = [var.acr_private_dns_zone_id]
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Role Assignments
###############################################################################

# Grant AKS kubelet identity AcrPull role on ACR
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = azurerm_container_registry.main.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}

# Grant AKS identity Managed Identity Operator for workload identity
resource "azurerm_role_assignment" "aks_identity_operator" {
  scope                = data.azurerm_resource_group.main.id
  role_definition_name = "Managed Identity Operator"
  principal_id         = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}

# Grant AKS identity Key Vault Secrets User for CSI driver
resource "azurerm_role_assignment" "aks_keyvault_secrets" {
  count = var.key_vault_secret_provider_enabled ? 1 : 0

  scope                = var.key_vault_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_kubernetes_cluster.main.key_vault_secrets_provider[0].secret_identity[0].object_id
}
