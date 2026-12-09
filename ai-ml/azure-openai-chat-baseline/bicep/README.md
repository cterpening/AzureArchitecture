# Azure OpenAI Chat Baseline Bicep

The subscription-scoped entry point creates and tags a resource group. Its outputs confirm the group and location. The model, network, storage, search and application parameters in the sample are reserved for a workload implementation. To provision the current workload and its model deployments, use the [Terraform entry point](../openai.tf).

Run `bicep build main.bicep` locally. To preview in an authorized subscription, run `az deployment sub what-if --location eastus --template-file main.bicep --parameters @parameters.example.json`. Model availability depends on the region, subscription and deployment SKU. [Current model inventory](../../MODEL_INVENTORY.md)
