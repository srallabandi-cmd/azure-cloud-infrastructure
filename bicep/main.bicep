// ============================================================================
// Azure Cloud Infrastructure - Main Bicep Deployment
// ============================================================================
// This template deploys a complete hub-spoke infrastructure including
// networking, AKS, and storage resources.
// ============================================================================

targetScope = 'subscription'

// ============================================================================
// Parameters
// ============================================================================

@description('The deployment environment (dev, staging, prod)')
@allowed([
  'dev'
  'staging'
  'prod'
])
param environment string

@description('Azure region for resource deployment')
param location string = 'eastus2'

@description('Project name used in resource naming conventions')
@minLength(2)
@maxLength(21)
param projectName string = 'myproject'

@description('Owner of the infrastructure resources')
param owner string = 'Platform Engineering'

@description('CIDR address space for the hub virtual network')
param hubVnetCidr string = '10.0.0.0/16'

@description('CIDR address space for the spoke virtual network')
param spokeVnetCidr string = '10.1.0.0/16'

@description('VM size for the AKS system node pool')
param aksSystemPoolVmSize string = 'Standard_D2s_v3'

@description('Minimum node count for the AKS system pool')
@minValue(1)
@maxValue(100)
param aksSystemPoolMinCount int = 1

@description('Maximum node count for the AKS system pool')
@minValue(1)
@maxValue(100)
param aksSystemPoolMaxCount int = 3

@description('Kubernetes version for the AKS cluster')
param kubernetesVersion string = '1.28'

@description('SKU for the storage account')
@allowed([
  'Standard_LRS'
  'Standard_GRS'
  'Standard_RAGRS'
  'Standard_ZRS'
  'Premium_LRS'
])
param storageAccountSku string = 'Standard_LRS'

@description('Number of days to retain blobs before deletion')
@minValue(1)
@maxValue(365)
param blobRetentionDays int = 30

// ============================================================================
// Variables
// ============================================================================

var namePrefix = '${projectName}-${environment}'
var resourceGroupName = 'rg-${namePrefix}'

var commonTags = {
  Environment: environment
  Project: projectName
  ManagedBy: 'Bicep'
  Owner: owner
}

// ============================================================================
// Resource Group
// ============================================================================

resource resourceGroup 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: resourceGroupName
  location: location
  tags: commonTags
}

// ============================================================================
// Module Deployments
// ============================================================================

@description('Deploy networking resources (hub-spoke topology)')
module networking 'modules/networking.bicep' = {
  name: 'networking-${namePrefix}'
  scope: resourceGroup
  params: {
    location: location
    namePrefix: namePrefix
    tags: commonTags
    hubVnetCidr: hubVnetCidr
    spokeVnetCidr: spokeVnetCidr
  }
}

@description('Deploy AKS cluster and related resources')
module aks 'modules/aks.bicep' = {
  name: 'aks-${namePrefix}'
  scope: resourceGroup
  params: {
    location: location
    namePrefix: namePrefix
    tags: commonTags
    kubernetesVersion: kubernetesVersion
    systemPoolVmSize: aksSystemPoolVmSize
    systemPoolMinCount: aksSystemPoolMinCount
    systemPoolMaxCount: aksSystemPoolMaxCount
    aksSubnetId: networking.outputs.aksSubnetId
  }
  dependsOn: [
    networking
  ]
}

@description('Deploy storage account and containers')
module storage 'modules/storage.bicep' = {
  name: 'storage-${namePrefix}'
  scope: resourceGroup
  params: {
    location: location
    namePrefix: namePrefix
    tags: commonTags
    storageAccountSku: storageAccountSku
    blobRetentionDays: blobRetentionDays
    privateEndpointSubnetId: networking.outputs.privateEndpointsSubnetId
    vnetId: networking.outputs.spokeVnetId
  }
  dependsOn: [
    networking
  ]
}

// ============================================================================
// Outputs
// ============================================================================

@description('Name of the deployed resource group')
output resourceGroupName string = resourceGroup.name

@description('ID of the spoke virtual network')
output spokeVnetId string = networking.outputs.spokeVnetId

@description('Name of the AKS cluster')
output aksClusterName string = aks.outputs.clusterName

@description('FQDN of the AKS cluster')
output aksClusterFqdn string = aks.outputs.clusterFqdn

@description('Name of the storage account')
output storageAccountName string = storage.outputs.storageAccountName
