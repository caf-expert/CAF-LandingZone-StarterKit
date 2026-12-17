using './azskmain.bicep'

param azskLocation = 'westeurope'
param azskprefix = 'azsk'
param azskTags = {
  Deployed_by: 'Azure Starter Kit'
}

param aszkBudgetName = 'AzureStarterKitBudget'
param azskTimeGrain = 'Monthly'
param azskBudgetAmount = 150
param azskEmailsForAlert = ['platform@example.com']
param azskActionGroupEmail = 'platform@example.com'
param azskAnomalyAlertEmail = 'finops@example.com'
param azskAnomalyAlertName = 'AzureStarterKitAnomalyAlert'

// Defaults start in the current month. Set and retain explicit dates after first deployment.
// Review inherited policies and diagnostics before enabling a second baseline.
param azskEnablePolicyAssignment = true
param azskEnableActivityLogExport = true
param azskEnableActivityLogAlerts = true
param azskEnableKeyVault = false
param azskEnableStorageAccount = false
param azskEnableTelemetry = false
