// modules/database.bicep — SQL Server and database with scoped firewall
//
// Remediated: firewall no longer allows 0.0.0.0-255.255.255.255.
// Only explicitly listed IP ranges and VNet subnet are allowed.
// Enhancement: diagnostic settings, VNet service endpoint integration.

@description('Azure region.')
param location string

@description('Environment name.')
param environment string

@description('Project name for resource naming.')
param projectName string

@description('Tags for all resources.')
param tags object

@secure()
@description('SQL administrator password.')
param sqlAdminPassword string

@description('Allowed IP ranges for SQL firewall rules.')
param allowedIpRanges array

@description('Subnet ID for VNet service endpoint integration.')
param subnetId string

@description('Log Analytics workspace ID for diagnostics.')
param logAnalyticsWorkspaceId string

var serverName = 'sql-${projectName}-${environment}'
var dbName = '${projectName}db'

resource sqlServer 'Microsoft.Sql/servers@2023-08-01-preview' = {
  name: serverName
  location: location
  tags: tags
  properties: {
    administratorLogin: 'sqladmin'
    administratorLoginPassword: sqlAdminPassword
    minimalTlsVersion: '1.2'
  }
}

// Scoped firewall rules — one per allowed range, no wildcard.
resource sqlFirewall 'Microsoft.Sql/servers/firewallRules@2023-08-01-preview' = [
  for (range, i) in allowedIpRanges: {
    parent: sqlServer
    name: 'AllowRange-${i}'
    properties: {
      startIpAddress: range.start
      endIpAddress: range.end
    }
  }
]

// VNet rule — allow traffic from the data subnet.
resource sqlVnetRule 'Microsoft.Sql/servers/virtualNetworkRules@2023-08-01-preview' = {
  parent: sqlServer
  name: 'AllowDataSubnet'
  properties: {
    virtualNetworkSubnetId: subnetId
    ignoreMissingVnetServiceEndpoint: false
  }
}

resource sqlDb 'Microsoft.Sql/servers/databases@2023-08-01-preview' = {
  parent: sqlServer
  name: dbName
  location: location
  tags: tags
  sku: {
    name: 'S1'
    tier: 'Standard'
  }
}

resource sqlDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${dbName}-diag'
  scope: sqlDb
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

output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName
output sqlServerName string = sqlServer.name
output databaseName string = sqlDb.name
