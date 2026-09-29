targetScope = 'tenant'

@description('Root Management Group ID (Tenant Root Group)')
param rootManagementGroupId string = 'mg-root'

@description('Workload prefix')
param workload string = 'contoso'

resource platformMg 'Microsoft.Management/managementGroups@2023-04-01' = {
  name: 'mg-${workload}-platform'
  properties: {
    displayName: 'Platform'
    details: {
      parent: {
        id: tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId)
      }
    }
  }
}

resource workloadsMg 'Microsoft.Management/managementGroups@2023-04-01' = {
  name: 'mg-${workload}-workloads'
  properties: {
    displayName: 'Workloads'
    details: {
      parent: {
        id: tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId)
      }
    }
  }
}

resource sandboxMg 'Microsoft.Management/managementGroups@2023-04-01' = {
  name: 'mg-${workload}-sandbox'
  properties: {
    displayName: 'Sandbox'
    details: {
      parent: {
        id: tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId)
      }
    }
  }
}

resource decommissionedMg 'Microsoft.Management/managementGroups@2023-04-01' = {
  name: 'mg-${workload}-decommissioned'
  properties: {
    displayName: 'Decommissioned'
    details: {
      parent: {
        id: tenantResourceId('Microsoft.Management/managementGroups', rootManagementGroupId)
      }
    }
  }
}

output platformMgId string = platformMg.id
output workloadsMgId string = workloadsMg.id
output sandboxMgId string = sandboxMg.id
output decommissionedMgId string = decommissionedMg.id
