import { roleAssignment, privateEndpoint } from './types.bicep'

param azskKeyVaultName string
param azskLocation string
param azskTags object
param workspaceResourceId string
param roleAssignments roleAssignment[] = []
param privateEndpoints privateEndpoint[] = []
param allowedIpAddresses string[] = []
param enableTelemetry bool = false

module keyVault 'br/public:avm/res/key-vault/vault:0.14.0' = {
  params: {
    name: '${azskKeyVaultName}${uniqueString(resourceGroup().id)}'
    location: azskLocation
    sku: 'standard'
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true
    enableVaultForDeployment: false
    enableVaultForDiskEncryption: false
    enableVaultForTemplateDeployment: false
    publicNetworkAccess: empty(allowedIpAddresses) ? 'Disabled' : 'Enabled'
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'None'
      ipRules: [for ip in allowedIpAddresses: { value: ip }]
      virtualNetworkRules: []
    }
    roleAssignments: roleAssignments
    privateEndpoints: [
      for endpoint in privateEndpoints: {
        subnetResourceId: endpoint.subnetResourceId
        privateDnsZoneGroup: {
          privateDnsZoneGroupConfigs: map(endpoint.privateDnsZoneResourceIds, zone => {
            privateDnsZoneResourceId: zone
          })
        }
      }
    ]
    diagnosticSettings: [
      {
        name: 'azsk-diagnostics'
        workspaceResourceId: workspaceResourceId
        logCategoriesAndGroups: [{ categoryGroup: 'audit' }]
        metricCategories: []
      }
    ]
    tags: azskTags
    enableTelemetry: enableTelemetry
  }
}

output resourceId string = keyVault.outputs.resourceId
