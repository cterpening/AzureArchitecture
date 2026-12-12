using './main.bicep'
var inputs=loadJsonContent('../example-connectivity.tfvars.json')
param name=inputs.name
param regions=inputs.regions
param workloadSubscriptionId=inputs.workload_subscription_id
param spokesPerHub=inputs.spokes_per_hub
param sshPublicKey=inputs.ssh_public_key
param circuitPeerings=inputs.circuit_peerings
