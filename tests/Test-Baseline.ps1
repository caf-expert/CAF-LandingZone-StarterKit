#requires -Version 7.0
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Assert-That([bool] $Condition, [string] $Message) {
    if (-not $Condition) { throw $Message }
}

function Build-Json([string[]] $Arguments) {
    $result = & bicep @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Bicep failed: $Arguments" }
    return ($result -join "`n") | ConvertFrom-Json -AsHashtable
}

function Get-Resources($Template) {
    if ($Template.resources -is [System.Collections.IDictionary]) {
        return @($Template.resources.Values)
    }
    return @($Template.resources)
}

function Get-Resource($Template, [string] $Type) {
    $matches = @(Get-Resources $Template | Where-Object type -EQ $Type)
    Assert-That ($matches.Count -eq 1) "Expected one $Type resource, found $($matches.Count)."
    return $matches[0]
}

function Assert-Value($Actual, $Expected, [string] $Message) {
    Assert-That ($Actual -ceq $Expected) "$Message Expected '$Expected', got '$Actual'."
}

$repo = Split-Path $PSScriptRoot -Parent
$main = Build-Json @('build', (Join-Path $repo 'azskmain.bicep'), '--stdout')
$builtParameters = Build-Json @('build-params', (Join-Path $repo 'azskmain.bicepparam'), '--stdout')
$null = Build-Json @('build-params', (Join-Path $PSScriptRoot 'options.bicepparam'), '--stdout')
$jsonParameters = Get-Content -Raw (Join-Path $repo 'azskmain.parameters.json') | ConvertFrom-Json -AsHashtable
$parameterFile = $builtParameters.parametersJson | ConvertFrom-Json -AsHashtable
foreach ($key in $jsonParameters.parameters.Keys) {
    Assert-That ($main.parameters.ContainsKey($key)) "Unknown JSON parameter: $key"
    Assert-That ($parameterFile.parameters.ContainsKey($key)) "Sample parameter formats differ: $key"
    Assert-Value ($jsonParameters.parameters[$key].value | ConvertTo-Json -Depth 20 -Compress) `
        ($parameterFile.parameters[$key].value | ConvertTo-Json -Depth 20 -Compress) "Sample formats differ for $key."
}
Assert-Value $jsonParameters.parameters.Count $parameterFile.parameters.Count 'Sample parameter count differs.'
Assert-That (-not $jsonParameters.parameters.ContainsKey('azskBudgetStartDate')) 'Example pins an aging budget start date.'
Assert-That (-not $jsonParameters.parameters.ContainsKey('azskBudgetEndDate')) 'Example pins an aging budget end date.'

$modules = $main.resources
Assert-That ((3 + $main.parameters.azskprefix.maxLength + 1 + 13) -le 24) `
    'The permitted prefix length must keep generated Key Vault names within 24 characters.'
$rgNames = $main.variables.resourceGroupNames
Assert-That ($rgNames.Contains("parameters('azskRgShared')") -and $rgNames.Contains("parameters('azskRgManagement')")) `
    'Created RGs must use the authoritative scope parameters, including custom names.'
Assert-That ($rgNames.Contains('union(')) 'RG names must be deduplicated when shared and management use the same RG.'
Assert-That (($main.variables.copy | ConvertTo-Json -Depth 20 -Compress).Contains("createArray('shared', 'management')")) `
    'Legacy suffixes must not recreate different shared/management RGs.'
Assert-Value $modules.azskActionGroup.resourceGroup "[parameters('azskRgShared')]" 'Action group scope mismatch.'
foreach ($name in @('azskLogAnalytics', 'azskKeyVault', 'azskStorageAcount')) {
    Assert-Value $modules[$name].resourceGroup "[parameters('azskRgManagement')]" "$name scope mismatch."
    Assert-That ($modules[$name].dependsOn -contains 'azskRGs') "$name must wait for RG creation."
}
Assert-Value $modules.azskLogAnalytics.condition "[empty(parameters('azskExistingWorkspaceResourceId'))]" `
    'Existing workspace must suppress workspace creation.'
$workspaceModule = Get-Resource $modules.azskLogAnalytics.properties.template 'Microsoft.Resources/deployments'
Assert-Value $workspaceModule.properties.parameters.features.value.disableLocalAuth $true `
    'A managed workspace must use Entra authentication.'
Assert-Value $workspaceModule.properties.parameters.dataRetention.value "[parameters('retentionInDays')]" `
    'Workspace retention must remain configurable.'
foreach ($name in @('activityLogExport', 'azskKeyVault', 'azskStorageAcount')) {
    $workspaceBinding = $modules[$name].properties.parameters.workspaceResourceId
    Assert-That ($workspaceBinding -is [string] -and
        $workspaceBinding.StartsWith("[if(not(empty(parameters('azskExistingWorkspaceResourceId')))") -and
        $workspaceBinding.Contains("reference('azskLogAnalytics')")) `
        "$name must lazily select the existing workspace or newly created workspace."
}
foreach ($entry in @{
    azskKeyVault = 'azskEnableKeyVault'
    azskStorageAcount = 'azskEnableStorageAccount'
    azskAnomalyAlert = 'azskEnableAnomalyAlert'
    azskPolicyInitiative = 'azskEnablePolicyAssignment'
    activityLogExport = 'azskEnableActivityLogExport'
    azskActivityLogAlert = 'azskEnableActivityLogAlerts'
}.GetEnumerator()) {
    Assert-Value $modules[$entry.Key].condition "[parameters('$($entry.Value)')]" "Missing opt-out for $($entry.Key)."
}

$vaultWrapper = $modules.azskKeyVault.properties.template
$vaultModule = Get-Resource $vaultWrapper 'Microsoft.Resources/deployments'
$vault = Get-Resource $vaultModule.properties.template 'Microsoft.KeyVault/vaults'
foreach ($flag in @('enableRbacAuthorization', 'enableSoftDelete', 'enablePurgeProtection')) {
    Assert-Value $vaultModule.properties.parameters[$flag].value $true "Key Vault $flag must be enabled."
}
foreach ($flag in @('enableVaultForDeployment', 'enableVaultForDiskEncryption', 'enableVaultForTemplateDeployment')) {
    Assert-Value $vaultModule.properties.parameters[$flag].value $false "Key Vault $flag must be opt-in."
}
Assert-Value $vault.properties.enableRbacAuthorization "[parameters('enableRbacAuthorization')]" 'AVM must apply Key Vault RBAC.'
Assert-Value $vaultModule.properties.parameters.publicNetworkAccess `
    "[if(empty(parameters('allowedIpAddresses')), createObject('value', 'Disabled'), createObject('value', 'Enabled'))]" 'Vault must default to private access.'
Assert-Value $vaultModule.properties.parameters.networkAcls.value.defaultAction 'Deny' 'Vault firewall must deny by default.'
Assert-Value $vaultModule.properties.parameters.roleAssignments.value "[parameters('roleAssignments')]" 'Vault roles must be configurable.'
Assert-Value $vaultModule.properties.parameters.diagnosticSettings.value[0].workspaceResourceId `
    "[parameters('workspaceResourceId')]" 'Vault diagnostics must use the selected workspace.'
foreach ($resourceModule in @($vaultModule, (Get-Resource $modules.azskStorageAcount.properties.template 'Microsoft.Resources/deployments'))) {
    $endpoints = $resourceModule.properties.parameters.privateEndpoints | ConvertTo-Json -Depth 20 -Compress
    Assert-That ($endpoints.Contains('subnetResourceId') -and $endpoints.Contains('privateDnsZoneResourceId')) `
        'Private endpoints must configure both subnet and DNS zone groups.'
}

$storageModule = Get-Resource $modules.azskStorageAcount.properties.template 'Microsoft.Resources/deployments'
$storage = Get-Resource $storageModule.properties.template 'Microsoft.Storage/storageAccounts'
Assert-Value $main.parameters.azskStorageRequireInfrastructureEncryption.defaultValue $false `
    'Updating legacy storage must not attempt to enable creation-time infrastructure encryption.'
Assert-Value $modules.azskStorageAcount.properties.parameters.requireInfrastructureEncryption.value `
    "[parameters('azskStorageRequireInfrastructureEncryption')]" 'Storage infrastructure encryption must be selectable for new accounts.'
Assert-Value $storageModule.properties.parameters.requireInfrastructureEncryption.value `
    "[parameters('requireInfrastructureEncryption')]" 'Storage wrapper must override the incompatible AVM infrastructure encryption default.'
foreach ($entry in @{ allowSharedKeyAccess = $false; supportsHttpsTrafficOnly = $true; allowBlobPublicAccess = $false }.GetEnumerator()) {
    Assert-Value $storageModule.properties.parameters[$entry.Key].value $entry.Value "Storage $($entry.Key) baseline missing."
    Assert-That ($storage.properties.Contains("'$($entry.Key)', parameters('$($entry.Key)')")) `
        "AVM must apply storage $($entry.Key)."
}
Assert-Value $storageModule.properties.parameters.publicNetworkAccess `
    "[if(empty(parameters('allowedIpAddresses')), createObject('value', 'Disabled'), createObject('value', 'Enabled'))]" 'Storage must default to private access.'
Assert-Value $storageModule.properties.parameters.blobServices.value.diagnosticSettings[0].workspaceResourceId `
    "[parameters('workspaceResourceId')]" 'Blob diagnostics must use the selected workspace.'

$export = $modules.activityLogExport.properties.parameters
Assert-Value $export.workspaceResourceId $modules.azskKeyVault.properties.parameters.workspaceResourceId `
    'Activity log and resource logs must share the selected workspace.'
$categoryJson = $export.logCategoriesAndGroups | ConvertTo-Json -Depth 20 -Compress
foreach ($category in @('Administrative', 'Security', 'ServiceHealth', 'ResourceHealth', 'Policy')) {
    Assert-That ($categoryJson.Contains($category)) "Activity Log export lacks $category."
}

$budget = Get-Resource $modules.azskAlerts.properties.template 'Microsoft.Consumption/budgets'
$notifications = $budget.properties.notifications.Values
Assert-Value @($notifications | Where-Object thresholdType -EQ 'Actual').Count 2 'Expected two actual-cost thresholds.'
Assert-Value @($notifications | Where-Object thresholdType -EQ 'Forecasted').Count 1 'Expected a forecast threshold in the same budget.'
$anomaly = Get-Resource $modules.azskAnomalyAlert.properties.template 'Microsoft.CostManagement/scheduledActions'
Assert-Value $anomaly.properties.schedule.endDate "[parameters('azskAnomalyAlertEndDate')]" 'Anomaly renewal date must be configurable.'

$alerts = $modules.azskActivityLogAlert.properties.template
$rules = $alerts.variables.rules | ConvertTo-Json -Depth 20 -Compress
foreach ($signal in @('ServiceHealth', 'ResourceHealth', 'Failed', 'Unavailable', 'Degraded')) {
    Assert-That ($rules.Contains($signal)) "Missing actionable alert signal: $signal."
}
$success = $alerts.resources.deploymentSuccess
Assert-Value $success.properties.parameters.enabled.value "[parameters('enableDeploymentSuccessAlert')]" `
    'Legacy success alert must be explicitly disabled by default, not left active in incremental deployments.'

$policies = Get-Content -Raw (Join-Path $repo 'module\policy-ids-libary\azskpolicydefinitions.json') | ConvertFrom-Json
$deprecatedIds = @('931e118d-50a1-4457-a5e4-78550e086c52', 'e3e008c3-56b9-4133-8fd7-d3347377402a', 'c3f317a7-a95c-4547-b7e7-11017ebdf2fe')
foreach ($policy in $policies) {
    Assert-That (($policy.policyDefinitionId.Split('/')[-1]) -notin $deprecatedIds) 'Deprecated policy reintroduced.'
    Assert-That ($policy.parameters.effect.value -cin @('Audit', 'AuditIfNotExists')) 'Starter policy must remain audit-only.'
}
Assert-Value @($policies.policyDefinitionReferenceId | Sort-Object -Unique).Count $policies.Count 'Duplicate policy reference IDs.'
$initiative = Get-Resource $modules.azskPolicyInitiative.properties.template 'Microsoft.Authorization/policySetDefinitions'
Assert-That (($initiative.properties | ConvertTo-Json -Depth 20 -Compress).Contains(".parameters")) `
    'Initiative must forward policy-specific parameters, not assume a single effect for every policy.'

Write-Output 'PASS: parameter parity, RG scopes, workspace reuse, opt-outs, security, diagnostics, alerts and policy regression checks.'
