param azskTags object
param azskActionGroup string
param enableDeploymentSuccessAlert bool = false
param enableTelemetry bool = false

var rules = [
  {
    name: 'azskDeploymentFailed'
    description: 'Investigate a failed ARM deployment.'
    conditions: [
      { field: 'category', equals: 'Administrative' }
      { field: 'operationName', equals: 'Microsoft.Resources/deployments/write' }
      { field: 'status', equals: 'Failed' }
    ]
  }
  {
    name: 'azskServiceHealth'
    description: 'Review Azure service incidents, maintenance, advisories and security notices.'
    conditions: [
      { field: 'category', equals: 'ServiceHealth' }
    ]
  }
  {
    name: 'azskResourceHealth'
    description: 'Investigate a resource becoming unavailable or degraded.'
    conditions: [
      { field: 'category', equals: 'ResourceHealth' }
      { field: 'properties.currentHealthStatus', containsAny: ['Unavailable', 'Degraded'] }
      { field: 'status', equals: 'Active' }
    ]
  }
]

module baselineAlerts 'br/public:avm/res/insights/activity-log-alert:0.4.2' = [
  for rule in rules: {
    params: {
      name: rule.name
      alertDescription: rule.description
      location: 'global'
      scopes: [subscription().id]
      conditions: rule.conditions
      actions: [{ actionGroupId: azskActionGroup }]
      tags: azskTags
      enableTelemetry: enableTelemetry
    }
  }
]

module deploymentSuccess 'br/public:avm/res/insights/activity-log-alert:0.4.2' = {
  params: {
    name: 'azskActivyLogAlertDeployment'
    enabled: enableDeploymentSuccessAlert
    alertDescription: 'Optional legacy notification for successful deployments.'
    scopes: [subscription().id]
    conditions: [
      { field: 'category', equals: 'Administrative' }
      { field: 'operationName', equals: 'Microsoft.Resources/deployments/write' }
      { field: 'status', equals: 'Succeeded' }
    ]
    actions: [{ actionGroupId: azskActionGroup }]
    tags: azskTags
    enableTelemetry: enableTelemetry
  }
}
