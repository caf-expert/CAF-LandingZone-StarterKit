targetScope = 'subscription'

param azskRgName string
param azskLocation string
param azskTags object
param enableTelemetry bool = false

module rg 'br/public:avm/res/resources/resource-group:0.4.4' = {
  params: {
    name: azskRgName
    location: azskLocation
    tags: azskTags
    enableTelemetry: enableTelemetry
  }
}

output azskRGName string = rg.outputs.name
