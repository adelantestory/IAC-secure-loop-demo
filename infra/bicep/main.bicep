// main.bicep — Admin Portal Infrastructure (Hardened)
//
// Modular orchestrator. Each resource group is a separate module.
// All six inherited misconfigurations remediated. Diagnostic settings
// enabled on all resources. Parameters extracted for multi-environment use.

targetScope = 'resourceGroup'

// ─── Parameters ────────────────────────────────────────────────────────────

@description('The Azure region for all resources.')
param location string

@description('Environment name used in resource naming and tagging.')
@allowed(['dev', 'staging', 'prod'])
param environment string

@description('Project name used in resource naming.')
param projectName string = 'adminportal'

@description('Tags applied to all resources.')
param tags object = {
  Environment: environment
  Project: 'AdminPortal'
  Owner: 'PlatformEngineering'
  CostCenter: 'IT-001'
  ManagedBy: 'Bicep'
}

@secure()
@description('SQL administrator password. Sourced from Key Vault in CI pipeline.')
param sqlAdminPassword string

@description('Allowed IP ranges for SQL Server firewall (CIDR notation).')
param sqlAllowedIpRanges array = []

@description('Allowed IP ranges for Key Vault network ACLs.')
param kvAllowedIpRanges array = []

// ─── Monitoring (deployed first — other modules reference the workspace) ──

module monitoring 'modules/monitoring.bicep' = {
  name: 'monitoring-${environment}'
  params: {
    location: location
    environment: environment
    projectName: projectName
    tags: tags
  }
}

// ─── Networking ────────────────────────────────────────────────────────────

module network 'modules/network.bicep' = {
  name: 'network-${environment}'
  params: {
    location: location
    environment: environment
    projectName: projectName
    tags: tags
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
  }
}

// ─── Key Vault ─────────────────────────────────────────────────────────────

module keyvault 'modules/keyvault.bicep' = {
  name: 'keyvault-${environment}'
  params: {
    location: location
    environment: environment
    projectName: projectName
    tags: tags
    allowedIpRanges: kvAllowedIpRanges
    subnetId: network.outputs.dataSubnetId
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
  }
}

// ─── Database ──────────────────────────────────────────────────────────────

module database 'modules/database.bicep' = {
  name: 'database-${environment}'
  params: {
    location: location
    environment: environment
    projectName: projectName
    tags: tags
    sqlAdminPassword: sqlAdminPassword
    allowedIpRanges: sqlAllowedIpRanges
    subnetId: network.outputs.dataSubnetId
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
  }
}

// ─── Web App ───────────────────────────────────────────────────────────────

module webapp 'modules/webapp.bicep' = {
  name: 'webapp-${environment}'
  params: {
    location: location
    environment: environment
    projectName: projectName
    tags: tags
    subnetId: network.outputs.webSubnetId
    keyVaultUri: keyvault.outputs.keyVaultUri
    keyVaultName: keyvault.outputs.keyVaultName
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
  }
}

// ─── Outputs ───────────────────────────────────────────────────────────────

output webAppUrl string = webapp.outputs.webAppUrl
output sqlServerFqdn string = database.outputs.sqlServerFqdn
output keyVaultUri string = keyvault.outputs.keyVaultUri
output logAnalyticsWorkspaceId string = monitoring.outputs.logAnalyticsWorkspaceId
