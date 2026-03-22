###############################################################################
# Log Analytics Workspace
###############################################################################

resource "azurerm_log_analytics_workspace" "main" {
  name                = "law-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = var.log_analytics_sku
  retention_in_days   = var.log_analytics_retention_days
  tags                = var.tags

  daily_quota_gb = var.daily_quota_gb

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Log Analytics Solutions
###############################################################################

resource "azurerm_log_analytics_solution" "container_insights" {
  solution_name         = "ContainerInsights"
  workspace_name        = azurerm_log_analytics_workspace.main.name
  workspace_resource_id = azurerm_log_analytics_workspace.main.id
  resource_group_name   = var.resource_group_name
  location              = var.location

  plan {
    publisher = "Microsoft"
    product   = "OMSGallery/ContainerInsights"
  }

  tags = var.tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

resource "azurerm_log_analytics_solution" "security_insights" {
  solution_name         = "SecurityInsights"
  workspace_name        = azurerm_log_analytics_workspace.main.name
  workspace_resource_id = azurerm_log_analytics_workspace.main.id
  resource_group_name   = var.resource_group_name
  location              = var.location

  plan {
    publisher = "Microsoft"
    product   = "OMSGallery/SecurityInsights"
  }

  tags = var.tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Application Insights
###############################################################################

resource "azurerm_application_insights" "main" {
  name                = "ai-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  workspace_id        = azurerm_log_analytics_workspace.main.id
  application_type    = "web"
  retention_in_days   = var.log_analytics_retention_days
  tags                = var.tags

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Action Group for Alerts
###############################################################################

resource "azurerm_monitor_action_group" "main" {
  name                = "ag-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  short_name          = substr(var.name_prefix, 0, 12)
  tags                = var.tags

  # Email receivers
  dynamic "email_receiver" {
    for_each = var.alert_email_receivers
    content {
      name                    = email_receiver.value.name
      email_address           = email_receiver.value.email_address
      use_common_alert_schema = true
    }
  }

  # Webhook receivers
  dynamic "webhook_receiver" {
    for_each = var.alert_webhook_receivers
    content {
      name                    = webhook_receiver.value.name
      service_uri             = webhook_receiver.value.service_uri
      use_common_alert_schema = true
    }
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Action Group for Critical Alerts
###############################################################################

resource "azurerm_monitor_action_group" "critical" {
  name                = "ag-critical-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  short_name          = "critical"
  tags                = var.tags

  dynamic "email_receiver" {
    for_each = var.alert_email_receivers
    content {
      name                    = "${email_receiver.value.name}-critical"
      email_address           = email_receiver.value.email_address
      use_common_alert_schema = true
    }
  }

  dynamic "webhook_receiver" {
    for_each = var.alert_webhook_receivers
    content {
      name                    = "${webhook_receiver.value.name}-critical"
      service_uri             = webhook_receiver.value.service_uri
      use_common_alert_schema = true
    }
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Metric Alerts - AKS Node CPU > 80%
###############################################################################

resource "azurerm_monitor_metric_alert" "aks_node_cpu" {
  count = var.aks_cluster_id != "" ? 1 : 0

  name                = "alert-aks-cpu-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  scopes              = [var.aks_cluster_id]
  description         = "Alert when AKS node CPU utilization exceeds 80%"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"
  tags                = var.tags

  criteria {
    metric_namespace = "Insights.Container/nodes"
    metric_name      = "cpuUsagePercentage"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 80

    dimension {
      name     = "host"
      operator = "Include"
      values   = ["*"]
    }
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Metric Alerts - AKS Pod Restart Count
###############################################################################

resource "azurerm_monitor_metric_alert" "aks_pod_restarts" {
  count = var.aks_cluster_id != "" ? 1 : 0

  name                = "alert-aks-restarts-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  scopes              = [var.aks_cluster_id]
  description         = "Alert when AKS pod restart count exceeds threshold"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"
  tags                = var.tags

  criteria {
    metric_namespace = "Insights.Container/pods"
    metric_name      = "restartingContainerCount"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 5

    dimension {
      name     = "kubernetes namespace"
      operator = "Include"
      values   = ["*"]
    }

    dimension {
      name     = "controllerName"
      operator = "Include"
      values   = ["*"]
    }
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Metric Alerts - AKS Memory Pressure
###############################################################################

resource "azurerm_monitor_metric_alert" "aks_node_memory" {
  count = var.aks_cluster_id != "" ? 1 : 0

  name                = "alert-aks-memory-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  scopes              = [var.aks_cluster_id]
  description         = "Alert when AKS node memory utilization exceeds 85%"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"
  tags                = var.tags

  criteria {
    metric_namespace = "Insights.Container/nodes"
    metric_name      = "memoryWorkingSetPercentage"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 85

    dimension {
      name     = "host"
      operator = "Include"
      values   = ["*"]
    }
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Metric Alerts - SQL DTU Usage
###############################################################################

resource "azurerm_monitor_metric_alert" "sql_dtu" {
  count = var.sql_database_id != "" ? 1 : 0

  name                = "alert-sql-dtu-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  scopes              = [var.sql_database_id]
  description         = "Alert when SQL database DTU consumption exceeds 80%"
  severity            = 2
  frequency           = "PT5M"
  window_size         = "PT15M"
  tags                = var.tags

  criteria {
    metric_namespace = "Microsoft.Sql/servers/databases"
    metric_name      = "dtu_consumption_percent"
    aggregation      = "Average"
    operator         = "GreaterThan"
    threshold        = 80
  }

  action {
    action_group_id = azurerm_monitor_action_group.main.id
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Metric Alerts - SQL Storage Usage
###############################################################################

resource "azurerm_monitor_metric_alert" "sql_storage" {
  count = var.sql_database_id != "" ? 1 : 0

  name                = "alert-sql-storage-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  scopes              = [var.sql_database_id]
  description         = "Alert when SQL database storage exceeds 90%"
  severity            = 1
  frequency           = "PT15M"
  window_size         = "PT1H"
  tags                = var.tags

  criteria {
    metric_namespace = "Microsoft.Sql/servers/databases"
    metric_name      = "storage_percent"
    aggregation      = "Maximum"
    operator         = "GreaterThan"
    threshold        = 90
  }

  action {
    action_group_id = azurerm_monitor_action_group.critical.id
  }

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Diagnostic Settings for AKS
###############################################################################

resource "azurerm_monitor_diagnostic_setting" "aks" {
  count = var.aks_cluster_id != "" ? 1 : 0

  name                       = "diag-aks-${var.name_prefix}"
  target_resource_id         = var.aks_cluster_id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category = "kube-apiserver"
  }

  enabled_log {
    category = "kube-audit"
  }

  enabled_log {
    category = "kube-audit-admin"
  }

  enabled_log {
    category = "kube-controller-manager"
  }

  enabled_log {
    category = "kube-scheduler"
  }

  enabled_log {
    category = "cluster-autoscaler"
  }

  enabled_log {
    category = "guard"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

###############################################################################
# Azure Dashboard
###############################################################################

resource "azurerm_portal_dashboard" "main" {
  name                = "dash-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  tags                = var.tags

  dashboard_properties = jsonencode({
    lenses = {
      "0" = {
        order = 0
        parts = {
          "0" = {
            position = {
              x          = 0
              y          = 0
              colSpan    = 6
              rowSpan    = 4
            }
            metadata = {
              type = "Extension/HubsExtension/PartType/MarkdownPart"
              inputs = []
              settings = {
                content = {
                  settings = {
                    content = <<-EOT
                      # Infrastructure Dashboard - ${var.name_prefix}

                      ## Quick Links
                      - [Log Analytics](https://portal.azure.com/#view/Microsoft_Azure_Monitoring_Logs/LogAnalyticsWorkspaceMenuBlade)
                      - [Application Insights](https://portal.azure.com/#view/AppInsightsExtension)
                      - [AKS Cluster](https://portal.azure.com/#view/HubsExtension/BrowseResource/resourceType/Microsoft.ContainerService%2FmanagedClusters)
                      - [SQL Databases](https://portal.azure.com/#view/HubsExtension/BrowseResource/resourceType/Microsoft.Sql%2Fservers%2Fdatabases)

                      ## Environment: ${var.name_prefix}
                    EOT
                    title   = "Infrastructure Overview"
                    subtitle = "Managed by Terraform"
                  }
                }
              }
            }
          }
          "1" = {
            position = {
              x          = 6
              y          = 0
              colSpan    = 6
              rowSpan    = 4
            }
            metadata = {
              type = "Extension/Microsoft_OperationsManagementSuite_Workspace/PartType/LogsDashboardPart"
              inputs = [
                {
                  name  = "resourceTypeMode"
                  value = "workspace"
                },
                {
                  name = "ComponentId"
                  value = {
                    Name           = azurerm_log_analytics_workspace.main.name
                    ResourceGroup  = var.resource_group_name
                    ResourceId     = azurerm_log_analytics_workspace.main.id
                    SubscriptionId = data.azurerm_client_config.current.subscription_id
                  }
                },
                {
                  name  = "Query"
                  value = "KubePodInventory | where TimeGenerated > ago(1h) | summarize count() by ClusterName, Namespace, PodStatus | order by count_ desc"
                },
                {
                  name  = "TimeRange"
                  value = "PT1H"
                }
              ]
              settings = {}
            }
          }
          "2" = {
            position = {
              x          = 0
              y          = 4
              colSpan    = 4
              rowSpan    = 3
            }
            metadata = {
              type = "Extension/Microsoft_OperationsManagementSuite_Workspace/PartType/LogsDashboardPart"
              inputs = [
                {
                  name  = "resourceTypeMode"
                  value = "workspace"
                },
                {
                  name = "ComponentId"
                  value = {
                    Name           = azurerm_log_analytics_workspace.main.name
                    ResourceGroup  = var.resource_group_name
                    ResourceId     = azurerm_log_analytics_workspace.main.id
                    SubscriptionId = data.azurerm_client_config.current.subscription_id
                  }
                },
                {
                  name  = "Query"
                  value = "Perf | where TimeGenerated > ago(1h) | where ObjectName == 'K8SNode' and CounterName == 'cpuUsageNanoCores' | summarize AvgCPU = avg(CounterValue) by Computer, bin(TimeGenerated, 5m) | render timechart"
                },
                {
                  name  = "TimeRange"
                  value = "PT1H"
                }
              ]
              settings = {
                content = {
                  settings = {
                    title = "AKS Node CPU Usage"
                  }
                }
              }
            }
          }
          "3" = {
            position = {
              x          = 4
              y          = 4
              colSpan    = 4
              rowSpan    = 3
            }
            metadata = {
              type = "Extension/Microsoft_OperationsManagementSuite_Workspace/PartType/LogsDashboardPart"
              inputs = [
                {
                  name  = "resourceTypeMode"
                  value = "workspace"
                },
                {
                  name = "ComponentId"
                  value = {
                    Name           = azurerm_log_analytics_workspace.main.name
                    ResourceGroup  = var.resource_group_name
                    ResourceId     = azurerm_log_analytics_workspace.main.id
                    SubscriptionId = data.azurerm_client_config.current.subscription_id
                  }
                },
                {
                  name  = "Query"
                  value = "Perf | where TimeGenerated > ago(1h) | where ObjectName == 'K8SNode' and CounterName == 'memoryWorkingSetBytes' | summarize AvgMemory = avg(CounterValue) by Computer, bin(TimeGenerated, 5m) | render timechart"
                },
                {
                  name  = "TimeRange"
                  value = "PT1H"
                }
              ]
              settings = {
                content = {
                  settings = {
                    title = "AKS Node Memory Usage"
                  }
                }
              }
            }
          }
          "4" = {
            position = {
              x          = 8
              y          = 4
              colSpan    = 4
              rowSpan    = 3
            }
            metadata = {
              type = "Extension/Microsoft_OperationsManagementSuite_Workspace/PartType/LogsDashboardPart"
              inputs = [
                {
                  name  = "resourceTypeMode"
                  value = "workspace"
                },
                {
                  name = "ComponentId"
                  value = {
                    Name           = azurerm_log_analytics_workspace.main.name
                    ResourceGroup  = var.resource_group_name
                    ResourceId     = azurerm_log_analytics_workspace.main.id
                    SubscriptionId = data.azurerm_client_config.current.subscription_id
                  }
                },
                {
                  name  = "Query"
                  value = "ContainerLog | where TimeGenerated > ago(1h) | where LogEntrySource == 'stderr' | summarize ErrorCount = count() by ContainerID, bin(TimeGenerated, 5m) | render timechart"
                },
                {
                  name  = "TimeRange"
                  value = "PT1H"
                }
              ]
              settings = {
                content = {
                  settings = {
                    title = "Container Error Logs"
                  }
                }
              }
            }
          }
        }
      }
    }
    metadata = {
      model = {
        timeRange = {
          value = {
            relative = {
              duration = 24
              timeUnit = 1
            }
          }
          type = "MsPortalFx.Composition.Configuration.ValueTypes.TimeRange"
        }
      }
    }
  })

  lifecycle {
    ignore_changes = [tags["CreatedDate"]]
  }
}

###############################################################################
# Data Sources
###############################################################################

data "azurerm_client_config" "current" {}
