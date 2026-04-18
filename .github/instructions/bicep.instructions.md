# Bicep File Instructions

When working on `.bicep` files in this repository, follow these specific conventions.

## Module structure

Each logical component gets its own module file under `infra/bicep/modules/`:
- `network.bicep` — VNet, subnets, NSGs
- `database.bicep` — SQL Server, databases, firewall rules
- `keyvault.bicep` — Key Vault, access policies, secrets
- `webapp.bicep` — App Service Plan, Web App, settings
- `monitoring.bicep` — Log Analytics, diagnostic settings

The main orchestrator is `infra/bicep/main.bicep` which calls modules and passes parameters.

## Parameter conventions

```bicep
@description('The Azure region for all resources.')
param location string

@description('Environment name used in resource naming.')
@allowed(['dev', 'staging', 'prod'])
param environment string

@description('Tags applied to all resources.')
param tags object = {
  Environment: environment
  Project: 'AdminPortal'
  ManagedBy: 'Bicep'
}

@secure()
@description('SQL administrator password. Sourced from Key Vault in CI.')
param sqlAdminPassword string
```

Always include `@description`. Use `@allowed` for enum-like values. Use `@secure()` for any credential.

## Azure Verified Modules

Prefer AVM modules from the public registry when available:

```bicep
module storageAccount 'br/public:avm/res/storage/storage-account:0.9.0' = {
  name: 'storageDeployment'
  params: {
    name: storageAccountName
    location: location
    skuName: 'Standard_LRS'
    tags: tags
  }
}
```

## Security defaults

- Key Vault: `enableSoftDelete: true`, `enablePurgeProtection: true`, `networkAcls.defaultAction: 'Deny'`
- Storage: `supportsHttpsTrafficOnly: true`, `allowBlobPublicAccess: false`, `minimumTlsVersion: 'TLS1_2'`
- App Service: `httpsOnly: true`, `ftpsState: 'Disabled'`
- SQL: firewall rules scoped to specific IPs or VNet subnets, never `0.0.0.0 - 255.255.255.255`
- NSG: default-deny, explicit allow rules with comments

## Diagnostic settings pattern

Every resource that supports diagnostics should include:

```bicep
resource diagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${resourceName}-diag'
  scope: targetResource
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
```
