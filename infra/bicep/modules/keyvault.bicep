// modules/keyvault.bicep — Key Vault with network ACLs and data protection
//
// Remediated: soft-delete and purge protection enabled, network ACLs default-deny.
// Enhancement: VNet integration, diagnostic settings.

@description('Azure region.')
param location string

@description('Environment name.')
param environment string

@description('Project name for resource naming.')
param projectName string

@description('Tags for all resources.')
param tags object

@description('Allowed IP ranges for Key Vault network ACLs.')
param allowedIpRanges array

@description('Subnet ID for VNet service endpoint integration.')
param subnetId string

@description('Log Analytics workspace ID for diagnostics.')
param logAnalyticsWorkspaceId string

var vaultName = 'kv-${projectName}-${environment}'

resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: vaultName
  location: location
  tags: tags
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: subscription().tenantId
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    enableRbacAuthorization: true
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
      ipRules: [
        for range in allowedIpRanges: {
          value: range
        }
      ]
      virtualNetworkRules: [
        {
          id: subnetId
        }
      ]
    }
  }
}

resource kvDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${vaultName}-diag'
  scope: keyVault
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      { categoryGroup: 'allLogs', enabled: true }
    ]
    metrics: [
      { category: 'AllMetrics', enabled: true }
    ]
  }
}

output keyVaultUri string = keyVault.properties.vaultUri
output keyVaultName string = keyVault.name
output keyVaultId string = keyVault.id
