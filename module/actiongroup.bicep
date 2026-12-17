param azskActionGroupName string = 'AzureStarterKitActionGroup'
param azskActionGroupEmail string
param azskTags object
param enableTelemetry bool = false

module actionGroup 'br/public:avm/res/insights/action-group:0.8.0' = {
  params: {
    name: azskActionGroupName
    groupShortName: 'azsk-actgrp'
    location: 'global'
    tags: azskTags
    enableTelemetry: enableTelemetry
    emailReceivers: [
      {
        name: '${azskActionGroupName}-email'
        emailAddress: azskActionGroupEmail
        useCommonAlertSchema: true
      }
    ]
  }
}

output azsk_actionGroups_name_resource_id string = actionGroup.outputs.resourceId
