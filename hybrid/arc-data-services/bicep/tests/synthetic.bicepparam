using '../main.bicep'

// Test-only values. The resource ID and storage classes do not identify a deployment.
param location = 'eastus2'
param customLocationId = '/subscriptions/11111111-1111-1111-1111-111111111111/resourceGroups/test-arc/providers/Microsoft.ExtendedLocation/customLocations/test-location'
param controllerProfile = loadJsonContent('../../tests/fixtures/control.json')
param controllerImage = {
  registry: 'registry.example.invalid'
  repository: 'test/arcdata'
  imageTag: 'fixture-only'
  imagePullPolicy: 'Always'
}
