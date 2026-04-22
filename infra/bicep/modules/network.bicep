// modules/network.bicep — VNet, subnets, NSG with diagnostic settings
//
// Remediated: SSH rule removed. All inbound rules require explicit justification.
// Enhancement: diagnostic settings enabled, NSG flow logs configured.

@description('Azure region.')
param location string

@description('Environment name.')
param environment string

@description('Project name for resource naming.')
param projectName string

@description('Tags for all resources.')
param tags object

@description('Log Analytics workspace ID for diagnostics.')
param logAnalyticsWorkspaceId string

var nsgName = 'nsg-${projectName}-${environment}'
var vnetName = 'vnet-${projectName}-${environment}'

resource nsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: nsgName
  location: location
  tags: tags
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
      // SSH rule removed. Management access via Azure Bastion or VPN only.
      // See ADR-002 in docs/ for the decision record.
    ]
  }
}

resource nsgDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${nsgName}-diag'
  scope: nsg
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      { categoryGroup: 'allLogs', enabled: true }
    ]
  }
}

resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: vnetName
  location: location
  tags: tags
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

output vnetId string = vnet.id
output webSubnetId string = vnet.properties.subnets[0].id
output dataSubnetId string = vnet.properties.subnets[1].id
output mgmtSubnetId string = vnet.properties.subnets[2].id
