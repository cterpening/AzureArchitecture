using './main.bicep'
var inputs=loadJsonContent('../../example-workloads.tfvars.json')
param name=inputs.name
param regions=inputs.regions
param spokesPerHub=inputs.spokes_per_hub
