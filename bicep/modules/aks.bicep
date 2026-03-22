// ============================================================================
// AKS Module - Azure Kubernetes Service
// ============================================================================

// ============================================================================
// Parameters
// ============================================================================

@description('Azure region for resource deployment')
param location string

@description('Prefix for resource naming')
param namePrefix string

@description('Tags to apply to all resources')
param tags object

@description('Kubernetes version for the AKS cluster')
param kubernetesVersion string = '1.28'

@description('VM size for the system node pool')
param systemPoolVmSize string = 'Standard_D2s_v3'

@description('Minimum node count for system pool auto-scaling')
@minValue(1)
@maxValue(100)
param systemPoolMinCount int = 1

@description('Maximum node count for system pool auto-scaling')
@minValue(1)
@maxValue(100)
param systemPoolMaxCount int = 3

@description('Subnet ID for AKS nodes')
param aksSubnetId string

@description('Whether to enable private cluster mode')
param privateClusterEnabled bool = false

@description('Log Analytics workspace ID for monitoring')
param logAnalyticsWorkspaceId string = ''

// ============================================================================
// Variables
// ============================================================================

var aksClusterName = 'aks-${namePrefix}'
var aksDnsPrefix = 'aks-${namePrefix}'
var acrName = replace('acr${namePrefix}', '-', '')

// ============================================================================
// User-Assigned Managed Identity
// ============================================================================

resource aksIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-aks-${namePrefix}'
  location: location
  tags: tags
}

// ============================================================================
// AKS Cluster
// ============================================================================

resource aksCluster 'Microsoft.ContainerService/managedClusters@2024-01-01' = {
  name: aksClusterName
  location: location
  tags: tags
  sku: {
    name: 'Base'
    tier: 'Free'
  }
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${aksIdentity.id}': {}
    }
  }
  properties: {
    dnsPrefix: aksDnsPrefix
    kubernetesVersion: kubernetesVersion
    enableRBAC: true
    nodeResourceGroup: 'MC_${namePrefix}'

    // Network profile - Azure CNI with Calico
    networkProfile: {
      networkPlugin: 'azure'
      networkPolicy: 'calico'
      loadBalancerSku: 'standard'
      serviceCidr: '172.16.0.0/16'
      dnsServiceIP: '172.16.0.10'
    }

    // System node pool (default)
    agentPoolProfiles: [
      {
        name: 'system'
        mode: 'System'
        vmSize: systemPoolVmSize
        count: systemPoolMinCount
        minCount: systemPoolMinCount
        maxCount: systemPoolMaxCount
        enableAutoScaling: true
        osDiskSizeGB: 128
        osDiskType: 'Managed'
        osType: 'Linux'
        osSKU: 'Ubuntu'
        vnetSubnetID: aksSubnetId
        maxPods: 50
        availabilityZones: [
          '1'
          '2'
          '3'
        ]
        nodeTaints: [
          'CriticalAddonsOnly=true:NoSchedule'
        ]
        nodeLabels: {
          'nodepool-type': 'system'
          environment: namePrefix
        }
        upgradeSettings: {
          maxSurge: '10%'
        }
      }
    ]

    // Private cluster configuration
    apiServerAccessProfile: {
      enablePrivateCluster: privateClusterEnabled
      enablePrivateClusterPublicFQDN: privateClusterEnabled
    }

    // AAD integration
    aadProfile: {
      managed: true
      enableAzureRBAC: true
    }

    // Auto-upgrade channel
    autoUpgradeProfile: {
      upgradeChannel: 'patch'
    }

    // OMS Agent (Container Insights)
    addonProfiles: {
      omsagent: {
        enabled: !empty(logAnalyticsWorkspaceId)
        config: !empty(logAnalyticsWorkspaceId) ? {
          logAnalyticsWorkspaceResourceID: logAnalyticsWorkspaceId
          useAADAuth: 'true'
        } : {}
      }
      azureKeyvaultSecretsProvider: {
        enabled: true
        config: {
          enableSecretRotation: 'true'
          rotationPollInterval: '2m'
        }
      }
    }

    // Workload Identity
    oidcIssuerProfile: {
      enabled: true
    }
    securityProfile: {
      workloadIdentity: {
        enabled: true
      }
    }
  }
}

// ============================================================================
// Azure Container Registry
// ============================================================================

resource acr 'Microsoft.ContainerRegistry/registries@2023-11-01-preview' = {
  name: acrName
  location: location
  tags: tags
  sku: {
    name: 'Premium'
  }
  properties: {
    adminUserEnabled: false
    publicNetworkAccess: 'Disabled'
    zoneRedundancy: 'Enabled'
    policies: {
      trustPolicy: {
        type: 'Notary'
        status: 'enabled'
      }
      retentionPolicy: {
        days: 30
        status: 'enabled'
      }
    }
    networkRuleSet: {
      defaultAction: 'Deny'
    }
  }
}

// ============================================================================
// Role Assignment - AcrPull for AKS
// ============================================================================

resource acrPullRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(acr.id, aksCluster.id, '7f951dda-4ed3-4680-a7ca-43fe172d538d')
  scope: acr
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '7f951dda-4ed3-4680-a7ca-43fe172d538d')
    principalId: aksCluster.properties.identityProfile.kubeletidentity.objectId
    principalType: 'ServicePrincipal'
  }
}

// ============================================================================
// Outputs
// ============================================================================

@description('Name of the AKS cluster')
output clusterName string = aksCluster.name

@description('ID of the AKS cluster')
output clusterId string = aksCluster.id

@description('FQDN of the AKS cluster')
output clusterFqdn string = privateClusterEnabled ? aksCluster.properties.privateFQDN : aksCluster.properties.fqdn

@description('Kubelet identity object ID')
output kubeletIdentityObjectId string = aksCluster.properties.identityProfile.kubeletidentity.objectId

@description('OIDC issuer URL')
output oidcIssuerUrl string = aksCluster.properties.oidcIssuerProfile.issuerURL

@description('ACR login server')
output acrLoginServer string = acr.properties.loginServer

@description('ACR ID')
output acrId string = acr.id
