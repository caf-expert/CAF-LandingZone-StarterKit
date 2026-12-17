targetScope = 'subscription'

var azskPolicySetName = 'Azure-StarterKist-governance-policy-set'
var azskPolicySetDisplayName = 'Azure Landing Zone Starter Kit - Basic Governance'
var azskPolicySetDescription = 'Assign the basic policies for Azure Landing Zone Starter Kit'

var defaultPolicyGroups = loadJsonContent('./policy-ids-libary/azskpolicygroups.json')
var defaultSecurityPolicies = loadJsonContent('./policy-ids-libary/azskpolicydefinitions.json')

resource azskPolicySet 'Microsoft.Authorization/policySetDefinitions@2025-03-01' = {
  name: azskPolicySetName
  properties: {
    displayName: azskPolicySetDisplayName
    description: azskPolicySetDescription
    policyType: 'Custom'
    metadata: {
      category: 'Landing Zone'
    }
    policyDefinitionGroups: [
      for definitiongroup in defaultPolicyGroups: {
        category: definitiongroup.category
        name: definitiongroup.name
        displayName: definitiongroup.displayname
      }
    ]
    policyDefinitions: [
      for defaultpolicy in defaultSecurityPolicies: {
        groupNames: [
          defaultpolicy.policyGroup
        ]
        policyDefinitionReferenceId: defaultpolicy.policyDefinitionReferenceId
        policyDefinitionId: defaultpolicy.policyDefinitionId
        parameters: defaultpolicy.parameters
      }
    ]
  }
}

resource azskPolicyAssignment 'Microsoft.Authorization/policyAssignments@2025-03-01' = {
  name: '${azskPolicySetName}-assignment'
  properties: {
    displayName: azskPolicySetDisplayName
    policyDefinitionId: azskPolicySet.id
    enforcementMode: 'Default'
    nonComplianceMessages: [
      {
        message: 'Review the audit finding. The starter baseline does not remediate resources or enforce MFA.'
      }
    ]
  }
}
