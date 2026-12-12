@description('Azure location of the existing Arc cluster and custom location.')
param location string
param environment string = 'dev'
param workload string = 'arc-data'
param owner string = 'platform-team'
param costCenter string = 'CC-001'
param dataClassification string = 'Internal'

@description('Full ARM ID of the custom location in this resource group, enabled for the Arc data services extension.')
param customLocationId string

@minLength(1)
type nonEmpty = string
// Extension versions can add Kubernetes profile fields of any JSON type.
#disable-next-line no-explicit-any
type profileValue = any

type volume = {
  className: nonEmpty
  accessMode: nonEmpty
  size: nonEmpty
  *: profileValue
}
type controlProfile = {
  apiVersion: nonEmpty
  kind: 'DataController'
  metadata: object
  spec: {
    infrastructure: 'azure' | 'aws' | 'gcp' | 'alibaba' | 'onpremises' | 'other'
    credentials: {
      serviceAccount: 'sa-arc-controller'
      *: profileValue
    }
    storage: {
      data: volume
      logs: volume
      *: profileValue
    }
    security: object
    @minLength(1)
    services: array
    settings: {
      azure: {
        connectionMode: 'direct'?
        *: profileValue
      }
      controller: object
      *: profileValue
    }
    *: profileValue
  }
}

@description('Contents of control.json from az arcdata dc config init for the target cluster.')
param controllerProfile controlProfile

@description('Docker configuration matched to the installed microsoft.arcdataservices extension.')
param controllerImage {
  registry: nonEmpty
  repository: nonEmpty
  imageTag: nonEmpty
  imagePullPolicy: 'Always' | 'IfNotPresent' | 'Never'
}

param enableMonitoring bool = true

@minValue(30)
@maxValue(730)
param logRetentionDays int = 30

var tags = {
  Environment: environment
  Workload: workload
  ManagedBy: 'Bicep'
  Owner: owner
  CostCenter: costCenter
  DataClassification: dataClassification
}
var dcName = 'arc-dc-${workload}-${environment}'

resource customLocation 'Microsoft.ExtendedLocation/customLocations@2021-08-15' existing = {
  name: last(split(customLocationId, '/'))
}

resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2022-10-01' = if (enableMonitoring) {
  name: 'log-${workload}-${environment}'
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: logRetentionDays
  }
}

resource arcDataController 'Microsoft.AzureArcData/dataControllers@2026-01-01' = {
  name: dcName
  location: location
  tags: tags
  extendedLocation: {
    name: customLocationId =~ customLocation.id ? customLocationId : fail('Supply a complete custom location ARM ID from this deployment resource group.')
    type: 'CustomLocation'
  }
  properties: {
    infrastructure: controllerProfile.spec.infrastructure
    k8sRaw: {
      apiVersion: startsWith(controllerProfile.apiVersion, 'arcdata.microsoft.com/v') ? controllerProfile.apiVersion : fail('Use an Arc data Kubernetes control profile.')
      kind: controllerProfile.kind
      metadata: {
        name: 'datacontroller'
        namespace: customLocation.properties.namespace
      }
      spec: union(controllerProfile.spec, {
        docker: controllerImage.imageTag =~ 'latest' ? fail('Use the image tag matching the installed extension.') : controllerImage
        settings: {
          azure: {
            subscription: subscription().subscriptionId
            resourceGroup: resourceGroup().name
            location: location
            connectionMode: 'direct'
            autoUploadLogs: enableMonitoring ? 'true' : 'false'
            autoUploadMetrics: enableMonitoring ? 'true' : 'false'
          }
          controller: {
            displayName: dcName
          }
        }
      })
    }
    ...(enableMonitoring ? {
      logAnalyticsWorkspaceConfig: {
        workspaceId: logAnalytics!.properties.customerId!
        primaryKey: logAnalytics!.listKeys().primarySharedKey!
      }
    } : {})
  }
}

@description('Direct-mode site coordinates consumed by the managed instance disaster recovery workflow.')
output recoverySite object = {
  subscription: subscription().subscriptionId
  resourceGroup: resourceGroup().name
  customLocation: customLocation.id
  controller: arcDataController.name
}
