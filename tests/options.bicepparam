using '../azskmain.bicep'

param azskEmailsForAlert = ['baseline-test@example.com']
param azskActionGroupEmail = 'baseline-test@example.com'
param azskAnomalyAlertEmail = 'baseline-test@example.com'
param azskBudgetAmount = 100
param azskRgShared = 'rg-custom-baseline'
param azskRgManagement = 'rg-custom-baseline'
param resourceGroups = ['shared', 'management', 'network', 'network']
param azskExistingWorkspaceResourceId = '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-central/providers/Microsoft.OperationalInsights/workspaces/law-central'
param azskEnableKeyVault = true
param azskEnableStorageAccount = true
param azskEnablePolicyAssignment = false
param azskEnableAnomalyAlert = false
param azskEnableActivityLogExport = false
param azskEnableActivityLogAlerts = false
param azskStorageSku = 'Standard_ZRS'
param azskStorageRequireInfrastructureEncryption = true
param azskKeyVaultAllowedIpAddresses = ['203.0.113.1/32']
param azskStorageAllowedIpAddresses = ['203.0.113.1/32']
param azskKeyVaultRoleAssignments = [
  {
    principalId: '00000000-0000-0000-0000-000000000001'
    principalType: 'Group'
    roleDefinitionIdOrName: 'Key Vault Secrets User'
  }
]
param azskStorageRoleAssignments = [
  {
    principalId: '00000000-0000-0000-0000-000000000001'
    principalType: 'Group'
    roleDefinitionIdOrName: 'Storage Blob Data Contributor'
  }
]
param azskKeyVaultPrivateEndpoints = [
  {
    subnetResourceId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/endpoints'
    privateDnsZoneResourceIds: [
      '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/privateDnsZones/privatelink.vaultcore.azure.net'
    ]
  }
]
param azskStoragePrivateEndpoints = [
  {
    subnetResourceId: '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/endpoints'
    privateDnsZoneResourceIds: [
      '/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/privateDnsZones/privatelink.blob.core.windows.net'
    ]
  }
]
