@export()
@sealed()
type roleAssignment = {
  principalId: string
  principalType: 'User' | 'Group' | 'ServicePrincipal'
  roleDefinitionIdOrName: string
}

@export()
@sealed()
type privateEndpoint = {
  subnetResourceId: string
  @minLength(1)
  privateDnsZoneResourceIds: string[]
}
