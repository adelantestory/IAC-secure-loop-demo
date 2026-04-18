// modules/webapp.bicep — App Service with HTTPS, Key Vault references, diagnostics
//
// Remediated: HTTPS enforced, FTP disabled, secrets moved to Key Vault references.
// Enhancement: diagnostic settings, managed identity for Key Vault access.

@description('Azure region.')
param location string

@description('Environment name.')
param environment string

@description('Project name for resource naming.')
param projectName string

@description('Tags for all resources.')
param tags object

@description('Subnet ID for VNet integration.')
param subnetId string

@description('Key Vault URI for secret references.')
param keyVaultUri string

@description('Key Vault name for access policy.')
param keyVaultName string

@description('Log Analytics workspace ID for diagnostics.')
param logAnalyticsWorkspaceId string

var planName = 'plan-${projectName}-${environment}'
var appName = 'app-${projectName}-${environment}'

resource appServicePlan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: planName
  location: location
  tags: tags
  sku: {
    name: 'S1'
    tier: 'Standard'
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
}

resource webApp 'Microsoft.Web/sites@2023-12-01' = {
  name: appName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: appServicePlan.id
    httpsOnly: true
    virtualNetworkSubnetId: subnetId
    siteConfig: {
      linuxFxVersion: 'DOTNETCORE|8.0'
      ftpsState: 'Disabled'
      alwaysOn: true
      minTlsVersion: '1.2'
      // Secrets sourced from Key Vault references — no hardcoded values.
      appSettings: [
        {
          name: 'StorageConnection'
          value: '@Microsoft.KeyVault(SecretUri=${keyVaultUri}secrets/StorageConnection/)'
        }
        {
          name: 'SqlConnection'
          value: '@Microsoft.KeyVault(SecretUri=${keyVaultUri}secrets/SqlConnection/)'
        }
      ]
    }
  }
}

resource webAppDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${appName}-diag'
  scope: webApp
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

output webAppUrl string = 'https://${webApp.properties.defaultHostName}'
output webAppPrincipalId string = webApp.identity.principalId
output webAppName string = webApp.name
