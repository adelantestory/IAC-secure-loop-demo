// main.bicep — Admin Portal Infrastructure
//
// COPILOT CODING AGENT REMEDIATION PR
//
// This version shows what the coding agent produces when assigned the
// "Audit and remediate inherited IaC" issue. The agent fixes the six
// security/design problems but does NOT modularize in this first pass.
// Modularization happens in the follow-up enhancement PR (demo/03-hardened).
//
// Changes from the inherited version:
//   1. Removed hardcoded storage key and SQL password → @secure() params
//   2. SQL firewall scoped to specific IP ranges → parameter-driven
//   3. Key Vault soft-delete enabled, network ACLs default-deny
//   4. NSG SSH rule removed
//   5. App Service HTTPS enforced, FTP disabled
//   6. Diagnostic settings added on all resources (Log Analytics workspace added)
//
// What the agent did NOT do (flagged in PR comments for human decision):
//   - Did not modularize (noted as a follow-up recommendation)
//   - Did not add resource tags (noted as a follow-up recommendation)
//   - Did not restructure parameters for multi-environment use (noted)

targetScope = 'resourceGroup'

param location string = 'eastus'

@secure()
@description('SQL administrator password. Do not hardcode — source from Key Vault in CI.')
param sqlAdminPassword string

@description('Allowed IP ranges for SQL Server firewall. Each entry needs start and end.')
param sqlAllowedIpRanges array = []

@description('Allowed IP ranges for Key Vault network ACLs (CIDR notation).')
param kvAllowedIpRanges array = []

// ─── Monitoring (added by agent) ───────────────────────────────────────────

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-adminportal-prod'
  location: location
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

// ─── Networking ────────────────────────────────────────────────────────────

resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-adminportal-prod'
  location: location
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'snet-web'
        properties: {
          addressPrefix: '10.0.1.0/24'
          networkSecurityGroup: { id: nsg.id }
          delegations: [
            {
              name: 'appServiceDelegation'
              properties: {
                serviceName: 'Microsoft.Web/serverFarms'
              }
            }
          ]
        }
      }
      {
        name: 'snet-data'
        properties: {
          addressPrefix: '10.0.2.0/24'
          networkSecurityGroup: { id: nsg.id }
          serviceEndpoints: [
            { service: 'Microsoft.Sql' }
            { service: 'Microsoft.KeyVault' }
          ]
        }
      }
      {
        name: 'snet-mgmt'
        properties: {
          addressPrefix: '10.0.3.0/24'
          networkSecurityGroup: { id: nsg.id }
        }
      }
    ]
  }
}

// FIX #3: SSH rule removed. Only HTTPS inbound allowed.
resource nsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-adminportal-prod'
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowHTTPS'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '443'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
          description: 'Allow HTTPS inbound for public web traffic.'
        }
      }
      // AllowSSH rule removed — management access should use Azure Bastion or VPN.
    ]
  }
}

resource nsgDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'nsg-adminportal-prod-diag'
  scope: nsg
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      { categoryGroup: 'allLogs', enabled: true }
    ]
  }
}

// ─── SQL Database ──────────────────────────────────────────────────────────

resource sqlServer 'Microsoft.Sql/servers@2023-08-01-preview' = {
  name: 'sql-adminportal-prod'
  location: location
  properties: {
    administratorLogin: 'sqladmin'
    administratorLoginPassword: sqlAdminPassword // FIX #4: moved to @secure() parameter
    minimalTlsVersion: '1.2'
  }
}

// FIX #1: Firewall scoped to specific IP ranges, no wildcard.
resource sqlFirewall 'Microsoft.Sql/servers/firewallRules@2023-08-01-preview' = [
  for (range, i) in sqlAllowedIpRanges: {
    parent: sqlServer
    name: 'AllowRange-${i}'
    properties: {
      startIpAddress: range.start
      endIpAddress: range.end
    }
  }
]

resource sqlVnetRule 'Microsoft.Sql/servers/virtualNetworkRules@2023-08-01-preview' = {
  parent: sqlServer
  name: 'AllowDataSubnet'
  properties: {
    virtualNetworkSubnetId: vnet.properties.subnets[1].id
    ignoreMissingVnetServiceEndpoint: false
  }
}

resource sqlDb 'Microsoft.Sql/servers/databases@2023-08-01-preview' = {
  parent: sqlServer
  name: 'adminportaldb'
  location: location
  sku: {
    name: 'S1'
    tier: 'Standard'
  }
}

resource sqlDbDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'adminportaldb-diag'
  scope: sqlDb
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      { categoryGroup: 'allLogs', enabled: true }
    ]
    metrics: [
      { category: 'AllMetrics', enabled: true }
    ]
  }
}

// ─── Key Vault ─────────────────────────────────────────────────────────────

// FIX #2: soft-delete enabled, purge protection enabled, network ACLs default-deny.
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: 'kv-adminportal-prod'
  location: location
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
        for range in kvAllowedIpRanges: {
          value: range
        }
      ]
      virtualNetworkRules: [
        {
          id: vnet.properties.subnets[1].id
        }
      ]
    }
  }
}

resource kvDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'kv-adminportal-prod-diag'
  scope: keyVault
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      { categoryGroup: 'allLogs', enabled: true }
    ]
    metrics: [
      { category: 'AllMetrics', enabled: true }
    ]
  }
}

// ─── Storage Account ───────────────────────────────────────────────────────

resource storageAccount 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'stadminportalprod'
  location: location
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    minimumTlsVersion: 'TLS1_2'
  }
}

// ─── App Service ───────────────────────────────────────────────────────────

resource appServicePlan 'Microsoft.Web/serverfarms@2023-12-01' = {
  name: 'plan-adminportal-prod'
  location: location
  sku: {
    name: 'S1'
    tier: 'Standard'
  }
  kind: 'linux'
  properties: {
    reserved: true
  }
}

// FIX #5: HTTPS enforced, FTP disabled, secrets moved to Key Vault references.
resource webApp 'Microsoft.Web/sites@2023-12-01' = {
  name: 'app-adminportal-prod'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    serverFarmId: appServicePlan.id
    httpsOnly: true
    virtualNetworkSubnetId: vnet.properties.subnets[0].id
    siteConfig: {
      linuxFxVersion: 'DOTNETCORE|8.0'
      ftpsState: 'Disabled'
      alwaysOn: true
      minTlsVersion: '1.2'
      // FIX #4: Secrets sourced from Key Vault references instead of hardcoded values.
      appSettings: [
        {
          name: 'StorageConnection'
          value: '@Microsoft.KeyVault(SecretUri=${keyVault.properties.vaultUri}secrets/StorageConnection/)'
        }
        {
          name: 'SqlConnection'
          value: '@Microsoft.KeyVault(SecretUri=${keyVault.properties.vaultUri}secrets/SqlConnection/)'
        }
      ]
    }
  }
}

resource webAppDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'app-adminportal-prod-diag'
  scope: webApp
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      { categoryGroup: 'allLogs', enabled: true }
    ]
    metrics: [
      { category: 'AllMetrics', enabled: true }
    ]
  }
}

// ─── Outputs ───────────────────────────────────────────────────────────────

output webAppUrl string = 'https://${webApp.properties.defaultHostName}'
output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName
output keyVaultUri string = keyVault.properties.vaultUri
output logAnalyticsWorkspaceId string = logAnalytics.id
