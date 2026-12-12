extension microsoftGraphV1
param applicationId string
param assignedUserId string
param excludedUserId string
@minLength(12)
@maxLength(12)
param awsAccountId string

resource enterprise 'Microsoft.Graph/servicePrincipals@v1.0' existing = {
  appId: applicationId
}
var roleArn = 'arn:aws:iam::${awsAccountId}:role/EntraFederationWitness'
var providerArn = 'arn:aws:iam::${awsAccountId}:saml-provider/EntraPilot'
var roles = filter(enterprise.appRoles ?? [], r => r.value == '${roleArn},${providerArn}' && r.isEnabled == true && contains(r.allowedMemberTypes ?? [], 'User'))
var eligible = enterprise.appRoleAssignmentRequired == true && enterprise.preferredSingleSignOnMode == 'saml' && length(roles) == 1 && toLower(assignedUserId) != toLower(excludedUserId)
resource pilot 'Microsoft.Graph/appRoleAssignedTo@v1.0' = {
  principalId: assignedUserId
  resourceId: enterprise.id
  appRoleId: eligible ? roles[0].id! : fail('Configure a dedicated assignment-required SAML application exposing the pilot AWS role, and supply two different users.')
}
output assignmentId string = pilot.id
