param azskLogAnalyticsName string
param azskLogAnalyticsLocation string = resourceGroup().location
param azskTags object = {}
@minValue(30)
@maxValue(730)
param retentionInDays int = 30
param enableTelemetry bool = false

module workspace 'br/public:avm/res/operational-insights/workspace:0.16.2' = {
  params: {
    name: azskLogAnalyticsName
    location: azskLogAnalyticsLocation
    skuName: 'PerGB2018'
    dataRetention: retentionInDays
    features: {
      disableLocalAuth: true
      enableLogAccessUsingOnlyResourcePermissions: true
    }
    forceCmkForQuery: false
    tags: azskTags
    enableTelemetry: enableTelemetry
  }
}

output resourceId string = workspace.outputs.resourceId
