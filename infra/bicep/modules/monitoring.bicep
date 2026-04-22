// modules/monitoring.bicep — Log Analytics workspace for centralized diagnostics
//
// This module is the foundation for observability. Deployed first so all
// other modules can reference the workspace ID for their diagnostic settings.

@description('Azure region.')
param location string

@description('Environment name.')
param environment string

@description('Project name for resource naming.')
param projectName string

@description('Tags for all resources.')
param tags object

var workspaceName = 'log-${projectName}-${environment}'

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 90
  }
}

output logAnalyticsWorkspaceId string = logAnalytics.id
output logAnalyticsWorkspaceName string = logAnalytics.name
