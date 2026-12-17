targetScope = 'subscription'

import { roleAssignment, privateEndpoint } from './module/types.bicep'

@description('Azure region for the baseline resources.')
param azskLocation string = 'westeurope'

@minLength(2)
@maxLength(7)
@description('Lowercase alphanumeric prefix; existing deployments should retain their prefix.')
param azskprefix string = 'aszk'

param azskTags object = {
  Deployed_by: 'Azure Starter Kit'
}

@description('Legacy parameter spelling retained for compatibility.')
param aszkBudgetName string = 'AzureStarterKitBudget'

@minLength(1)
@maxLength(5)
param azskEmailsForAlert string[]
@minLength(3)
param azskActionGroupEmail string
@minValue(1)
param azskBudgetAmount int

@allowed(['Monthly', 'Quarterly', 'Annually'])
param azskTimeGrain string = 'Monthly'

@description('First day of the current budget period on first deployment; keep fixed for subsequent deployments.')
param azskBudgetStartDate string = utcNow('yyyy-MM-01')
param azskBudgetEndDate string = dateTimeAdd(azskBudgetStartDate, 'P10Y', 'yyyy-MM-dd')

@minValue(1)
@maxValue(1000)
param azskBudgetFirstThreshold int = 80
@minValue(1)
@maxValue(1000)
param azskBudgetSecondThreshold int = 100
@minValue(1)
@maxValue(1000)
param azskBudgetForecastThreshold int = 100

param azskEnableAnomalyAlert bool = true
@minLength(3)
param azskAnomalyAlertEmail string
param azskAnomalyAlertDisplayName string = 'Azure Starter Kit Anomaly Alert'
param azskAnomalyAlertName string = '${azskprefix}AnomalyAlert'
param azskAnomalyAlertEmailSubject string = 'Azure Starter Kit - Anomaly Alert detected'
@description('Renew before the end date. Defaults are evaluated again on each deployment.')
param azskAnomalyAlertStartDate string = utcNow('yyyy-MM-ddTHH:mm:ssZ')
param azskAnomalyAlertEndDate string = dateTimeAdd(azskAnomalyAlertStartDate, 'P1Y')

@description('Additional legacy RG suffixes. Shared and management names below are authoritative.')
param resourceGroups string[] = ['shared', 'network', 'management']
param azskRgShared string = 'rg-${azskprefix}-shared'
param azskRgManagement string = 'rg-${azskprefix}-management'

param azskEnableKeyVault bool = false
@description('No baseline component requires storage. Existing accounts are not deleted by an incremental deployment.')
param azskEnableStorageAccount bool = false
@allowed(['Standard_LRS', 'Standard_ZRS', 'Standard_GRS', 'Standard_GZRS', 'Standard_RAGRS', 'Standard_RAGZRS'])
param azskStorageSku string = 'Standard_LRS'
@description('Creation-time double encryption. Enable only for new accounts or accounts already created with infrastructure encryption.')
param azskStorageRequireInfrastructureEncryption bool = false
param azskKeyVaultRoleAssignments roleAssignment[] = []
param azskStorageRoleAssignments roleAssignment[] = []
param azskKeyVaultPrivateEndpoints privateEndpoint[] = []
@description('Private endpoints for the optional Blob service only.')
param azskStoragePrivateEndpoints privateEndpoint[] = []
@description('IPv4 addresses/CIDRs. Non-empty allowlists enable restricted public access; otherwise public access is disabled.')
param azskKeyVaultAllowedIpAddresses string[] = []
param azskStorageAllowedIpAddresses string[] = []

@description('Full resource ID of an existing workspace. No changes are made to that workspace.')
param azskExistingWorkspaceResourceId string = ''
@minValue(30)
@maxValue(730)
param azskLogRetentionInDays int = 30
@description('Disable if an inherited ALZ policy already exports subscription activity logs.')
param azskEnableActivityLogExport bool = true
@description('Disable to avoid duplicate rules if the platform already owns subscription alerts.')
param azskEnableActivityLogAlerts bool = true
param azskEnableDeploymentSuccessAlert bool = false
@description('Audit-only starter initiative; disable when centrally managed policies cover these controls.')
param azskEnablePolicyAssignment bool = true
@description('AVM usage telemetry. Does not disable the diagnostic logs configured by this baseline.')
param azskEnableTelemetry bool = false

var additionalResourceGroupNames = [
  for suffix in filter(resourceGroups, suffix => !contains(['shared', 'management'], suffix)): 'rg-${azskprefix}-${suffix}'
]
var resourceGroupNames = union([azskRgShared, azskRgManagement], additionalResourceGroupNames)

module azskRGs 'module/resourcegroup.bicep' = [
  for rgName in resourceGroupNames: {
    name: 'azskRG-${uniqueString(rgName)}'
    params: {
      azskLocation: azskLocation
      azskRgName: rgName
      azskTags: azskTags
      enableTelemetry: azskEnableTelemetry
    }
  }
]

module azskActionGroup 'module/actiongroup.bicep' = {
  name: 'azskActionGroup'
  scope: resourceGroup(azskRgShared)
  dependsOn: [azskRGs]
  params: {
    azskActionGroupName: 'AzureStarterKitActionGroup'
    azskActionGroupEmail: azskActionGroupEmail
    azskTags: azskTags
    enableTelemetry: azskEnableTelemetry
  }
}

module azskAlerts 'module/budgetalert.bicep' = {
  name: 'azskBudgetAlerts'
  params: {
    azskBudgetName: aszkBudgetName
    azskBudgetAmount: azskBudgetAmount
    azskBudgetEndDate: azskBudgetEndDate
    azskBudgetStartDate: azskBudgetStartDate
    azskBudgetFirstThreshold: azskBudgetFirstThreshold
    azskBudgetSecondThreshold: azskBudgetSecondThreshold
    azskBudgetForecastThreshold: azskBudgetForecastThreshold
    azskEmails: azskEmailsForAlert
    azskTimeGrain: azskTimeGrain
  }
}

module azskActivityLogAlert 'module/activitylogalerts.bicep' = if (azskEnableActivityLogAlerts) {
  scope: resourceGroup(azskRgShared)
  name: '${azskprefix}ActivityLogAlert'
  params: {
    azskTags: azskTags
    azskActionGroup: azskActionGroup.outputs.azsk_actionGroups_name_resource_id
    enableDeploymentSuccessAlert: azskEnableDeploymentSuccessAlert
    enableTelemetry: azskEnableTelemetry
  }
}

module azskAnomalyAlert 'module/anomalyalert.bicep' = if (azskEnableAnomalyAlert) {
  name: '${azskprefix}AnomlayAlert'
  params: {
    azskAnomalyAlertDisplayName: azskAnomalyAlertDisplayName
    azskAnomalyAlertName: azskAnomalyAlertName
    azskAnomalyAlertEmail: azskAnomalyAlertEmail
    azskAnomalyAlertEmailSubject: azskAnomalyAlertEmailSubject
    azskAnomalyAlertStartDate: azskAnomalyAlertStartDate
    azskAnomalyAlertEndDate: azskAnomalyAlertEndDate
  }
}

module azskPolicyInitiative 'module/policyinitiative.bicep' = if (azskEnablePolicyAssignment) {
  name: 'azskPolicyInitiative'
}

module azskLogAnalytics 'module/loganalytics.bicep' = if (empty(azskExistingWorkspaceResourceId)) {
  name: 'azskLogAnalytics'
  scope: resourceGroup(azskRgManagement)
  dependsOn: [azskRGs]
  params: {
    azskLogAnalyticsName: 'la-${azskprefix}-management'
    azskLogAnalyticsLocation: azskLocation
    azskTags: azskTags
    retentionInDays: azskLogRetentionInDays
    enableTelemetry: azskEnableTelemetry
  }
}

var workspaceResourceId = !empty(azskExistingWorkspaceResourceId)
  ? azskExistingWorkspaceResourceId
  : azskLogAnalytics!.outputs.resourceId

module activityLogExport 'br/public:avm/res/insights/diagnostic-setting:0.1.4' = if (azskEnableActivityLogExport) {
  name: 'azskActivityLogExport'
  params: {
    name: '${azskprefix}-activity-logs'
    location: azskLocation
    workspaceResourceId: workspaceResourceId
    enableTelemetry: azskEnableTelemetry
    metricCategories: []
    logCategoriesAndGroups: [
      for category in [
        'Administrative'
        'Security'
        'ServiceHealth'
        'Alert'
        'Recommendation'
        'Policy'
        'Autoscale'
        'ResourceHealth'
      ]: {
        category: category
        enabled: true
      }
    ]
  }
}

module azskKeyVault 'module/keyvault.bicep' = if (azskEnableKeyVault) {
  scope: resourceGroup(azskRgManagement)
  name: 'azskKeyVault'
  dependsOn: [azskRGs]
  params: {
    azskKeyVaultName: 'kv-${azskprefix}-'
    azskLocation: azskLocation
    azskTags: azskTags
    workspaceResourceId: workspaceResourceId
    roleAssignments: azskKeyVaultRoleAssignments
    privateEndpoints: azskKeyVaultPrivateEndpoints
    allowedIpAddresses: azskKeyVaultAllowedIpAddresses
    enableTelemetry: azskEnableTelemetry
  }
}

module azskStorageAcount 'module/storageaccount.bicep' = if (azskEnableStorageAccount) {
  scope: resourceGroup(azskRgManagement)
  name: 'azskStorageAccount'
  dependsOn: [azskRGs]
  params: {
    azskStorageAccountName: 'sa${azskprefix}'
    azskLocation: azskLocation
    azskTags: azskTags
    azskSkuName: azskStorageSku
    requireInfrastructureEncryption: azskStorageRequireInfrastructureEncryption
    workspaceResourceId: workspaceResourceId
    roleAssignments: azskStorageRoleAssignments
    privateEndpoints: azskStoragePrivateEndpoints
    allowedIpAddresses: azskStorageAllowedIpAddresses
    enableTelemetry: azskEnableTelemetry
  }
}

output logAnalyticsWorkspaceResourceId string = workspaceResourceId
output actionGroupResourceId string = azskActionGroup.outputs.azsk_actionGroups_name_resource_id
