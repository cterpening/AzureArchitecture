targetScope = 'resourceGroup'

@description('Dedicated pilot group and emergency access group object IDs.')
param pilotGroupId string
param emergencyGroupId string
param enforce bool = false

var profiles = loadJsonContent('terraform/profiles.json')
var pilot = toLower(pilotGroupId) != toLower(emergencyGroupId) && !empty(pilotGroupId) && !empty(emergencyGroupId) ? pilotGroupId : fail('Supply two distinct group object IDs.')

// Supply the rendered bodies to the Graph deployment command in the runbook.
output policies array = [for profile in items(profiles): {
  key: profile.key
  body: {
    displayName: 'Exchange pilot - ${profile.value.name}'
    state: enforce ? 'enabled' : 'enabledForReportingButNotEnforced'
    conditions: union({
      applications: { includeApplications: ['00000002-0000-0ff1-ce00-000000000000'] }
      users: { includeGroups: [pilot], excludeGroups: [emergencyGroupId] }
      clientAppTypes: profile.value.clients
    }, empty(profile.value.platforms) ? {} : { platforms: { includePlatforms: profile.value.platforms } })
    grantControls: {
      operator: 'AND'
      builtInControls: profile.value.controls
    }
  }
}]
