import { roleAssignment, privateEndpoint } from './types.bicep'

param azskStorageAccountName string
param azskLocation string
param azskSkuName string = 'Standard_LRS'
@description('Do not inherit the AVM true default: infrastructure encryption cannot be enabled on an existing legacy account.')
param requireInfrastructureEncryption bool = false
param azskTags object
param workspaceResourceId string
param roleAssignments roleAssignment[] = []
param privateEndpoints privateEndpoint[] = []
param allowedIpAddresses string[] = []
param enableTelemetry bool = false

module storage 'br/public:avm/res/storage/storage-account:0.33.4' = {
  params: {
    name: '${azskStorageAccountName}${uniqueString(resourceGroup().id)}'
    location: azskLocation
    kind: 'StorageV2'
    skuName: azskSkuName
    requireInfrastructureEncryption: requireInfrastructureEncryption
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    allowSharedKeyAccess: false
    defaultToOAuthAuthentication: true
    publicNetworkAccess: empty(allowedIpAddresses) ? 'Disabled' : 'Enabled'
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'None'
      ipRules: [for ip in allowedIpAddresses: { value: ip, action: 'Allow' }]
      virtualNetworkRules: []
    }
    roleAssignments: roleAssignments
    privateEndpoints: [
      for endpoint in privateEndpoints: {
        service: 'blob'
        subnetResourceId: endpoint.subnetResourceId
        privateDnsZoneGroup: {
          privateDnsZoneGroupConfigs: map(endpoint.privateDnsZoneResourceIds, zone => {
            privateDnsZoneResourceId: zone
          })
        }
      }
    ]
    blobServices: {
      deleteRetentionPolicyEnabled: true
      deleteRetentionPolicyDays: 7
      containerDeleteRetentionPolicyEnabled: true
      containerDeleteRetentionPolicyDays: 7
      diagnosticSettings: [
        {
          name: 'azsk-blob-diagnostics'
          workspaceResourceId: workspaceResourceId
          logCategoriesAndGroups: [{ categoryGroup: 'allLogs' }]
          metricCategories: []
        }
      ]
    }
    fileServices: {}
    queueServices: {}
    tableServices: {}
    tags: azskTags
    enableTelemetry: enableTelemetry
  }
}

output resourceId string = storage.outputs.resourceId
