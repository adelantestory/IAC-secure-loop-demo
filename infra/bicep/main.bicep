// main.bicep — Admin Portal Infrastructure
//
// Deploys the admin portal stack: App Service, SQL Database, Key Vault,
// VNet with subnets, NSG, and a Storage Account.
//
// NOTE: This file was written by a previous team over ~18 months. It works —
// resources deploy and the app runs. But it has never been through a security
// review, has no modules, no parameterization for multi-environment use,
// no resource tags, and no diagnostic settings.
//
// This is the "inherited mess" that the demo starts from.

targetScope = 'resourceGroup'

param location string = 'eastus'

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
        }
      }
      {
        name: 'snet-mgmt'
        properties: {
          addressPrefix: '10.0.3.0/24'
        }
      }
    ]
  }
}

// PLANTED PROBLEM #3: NSG allows inbound SSH from any source.
// A previous engineer added this "temporarily" for troubleshooting and never removed it.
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
        }
      }
      {
        name: 'AllowSSH'
        properties: {
          priority: 200
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourcePortRange: '*'
          destinationPortRange: '22'
          sourceAddressPrefix: '*'
          destinationAddressPrefix: '*'
        }
      }
    ]
  }
}

// ─── SQL Database ──────────────────────────────────────────────────────────

resource sqlServer 'Microsoft.Sql/servers@2023-08-01-preview' = {
  name: 'sql-adminportal-prod'
  location: location
  properties: {
    administratorLogin: 'sqladmin'
    administratorLoginPassword: 'P@ssw0rd2024!' // TODO: move to Key Vault
  }
}

// PLANTED PROBLEM #1: Firewall rule allows all Azure IPs and all external IPs.
// The original team set 0.0.0.0 - 255.255.255.255 because "it wouldn't connect otherwise."
resource sqlFirewall 'Microsoft.Sql/servers/firewallRules@2023-08-01-preview' = {
  parent: sqlServer
  name: 'AllowAll'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '255.255.255.255'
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

// ─── Key Vault ─────────────────────────────────────────────────────────────

// PLANTED PROBLEM #2: Key Vault has no network ACLs (public access) and soft-delete disabled.
// The original team disabled soft delete because "keys kept coming back after we deleted them."
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: 'kv-adminportal-prod'
  location: location
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: subscription().tenantId
    enableSoftDelete: false
    enablePurgeProtection: false
    accessPolicies: []
    networkAcls: {
      defaultAction: 'Allow'
      bypass: 'None'
    }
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

// PLANTED PROBLEM #5: HTTP-only (HTTPS not enforced), FTP enabled.
// The original team never configured HTTPS enforcement or disabled FTP.
resource webApp 'Microsoft.Web/sites@2023-12-01' = {
  name: 'app-adminportal-prod'
  location: location
  properties: {
    serverFarmId: appServicePlan.id
    httpsOnly: false
    virtualNetworkSubnetId: vnet.properties.subnets[0].id
    siteConfig: {
      linuxFxVersion: 'DOTNETCORE|8.0'
      ftpsState: 'AllAllowed'
      alwaysOn: true
      // PLANTED PROBLEM #4: Storage connection string hardcoded in app settings.
      // The original team pasted this directly instead of using a Key Vault reference.
      appSettings: [
        {
          name: 'APPINSIGHTS_INSTRUMENTATIONKEY'
          value: '00000000-0000-0000-0000-000000000000'
        }
        {
          name: 'StorageConnection'
          value: 'DefaultEndpointsProtocol=https;AccountName=stadminportalprod;AccountKey=dGhpcyBpcyBhIGZha2Ugc3RvcmFnZSBhY2NvdW50IGtleSBmb3IgZGVtbyBwdXJwb3Nlcw==;EndpointSuffix=core.windows.net'
        }
        {
          name: 'SqlConnection'
          value: 'Server=tcp:sql-adminportal-prod.database.windows.net,1433;Database=adminportaldb;User ID=sqladmin;Password=P@ssw0rd2024!;'
        }
      ]
    }
  }
}

// PLANTED PROBLEM #6: No diagnostic settings on any resource.
// There is zero observability infrastructure. No logs ship anywhere.
// This is a design gap — not a syntax error, not a vulnerability per se,
// but a production-readiness failure that Copilot code review should flag.

// ─── Outputs ───────────────────────────────────────────────────────────────

output webAppUrl string = 'https://${webApp.properties.defaultHostName}'
output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName
output keyVaultUri string = keyVault.properties.vaultUri
