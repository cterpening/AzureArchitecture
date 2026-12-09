# Route one APIM subscription to a second model deployment

This variant stages a second chat deployment on the same Azure OpenAI account. All clients use the existing `POST /openai/deployments/gpt-4o/chat/completions` URL. The gateway selects the candidate for one authenticated APIM subscription when the operator enables the switch. This implements the single-instance topology in the Architecture Center article. Both deployments use the same Azure region, Azure subscription and Regional Standard deployment type. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/guide/generative-ai-gateway-multiple-models) · [Routing policy](model-routing-policy.xml)

## Stage a candidate

1. Confirm that the chosen chat model, version, API version and request parameters are supported together. Check regional availability and the assigned quota before deployment. The extra deployment allocates the chosen capacity in thousands of TPM. Calls to it are billed at that model’s rate. Local tests use the repository's regional model examples. A production choice needs an approved workload, budget and quota. [Model inventory](../MODEL_INVENTORY.md) · [Regional offers](https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure-region-availability?pivots=standard)
2. Select a dedicated, active **APIM subscription** scoped to the original gateway API. Use the subscription's resource name (the final GUID after `/service/<apim>/subscriptions/`) as `canary_subscription_id`. The example requires a GUID-named APIM subscription. Its key stays with the caller. [APIM subscriptions](https://learn.microsoft.com/en-us/azure/api-management/api-management-subscriptions)
3. Add the following to your existing [Terraform inputs](terraform/terraform.tfvars.example), or set the equivalent Bicep parameter in a `.bicepparam` file for the [main entry](bicep/main.bicep). Use the [starter preview procedure](README.md#validate-and-preview). Omit the configuration entirely for the original single-deployment behavior.

```hcl
model_routing = {
  model_name             = "gpt-5.1"
  model_version          = "2025-11-13"
  capacity_tpm_thousands = 10
  canary_subscription_id = "<APIM-subscription-guid>"
  use_candidate          = false
}
```

```bicep
param modelRouting = {
  modelName: 'gpt-5.1'
  modelVersion: '2025-11-13'
  capacityTpmThousands: 10
  canarySubscriptionId: '<APIM-subscription-guid>'
  useCandidate: false
}
```

The first deployment installs the operation policy before provisioning the regional `chat-candidate` deployment. The original deployment stays in service. Review any existing operation policy at `azure-openai/operations/chatcompletions_create/policies/policy` and any existing `chat-candidate` before adoption. Import resources into Terraform state where appropriate. Bicep updates resources with the same names. [Terraform resources](terraform/model-routing.tf) · [Bicep resources](bicep/main.bicep)

## Enable, observe and roll back

| Mode | Selected APIM subscription | Other valid subscriptions | Direct request to the gateway for `chat-candidate` |
| --- | --- | --- | --- |
| Candidate staged, switch off | Primary | Primary | HTTP 404 |
| Switch on | Candidate | Primary | HTTP 404 |

After the candidate has provisioned and is ready, set `use_candidate` / `useCandidate` to true and preview the policy change. Send the same chat request using the selected subscription and a separate control subscription. Verify the backend deployment and token usage using the [saved usage query](queries/usage.kql) when monitoring is enabled. Check latency, throttling and output quality over representative traffic. Model-specific fields in requests must work on the deployment that serves them. A candidate error returns to its caller. A separate APIM service, multi-account or cross-region failover and retry-on-throttle need different routing policies.

Set the switch back to false to return all traffic to the original deployment. This rollback preserves candidate capacity for investigation. With routing configured, the server accepts the original public alias only. It preserves the caller’s API version when rewriting the candidate request. Callers with direct credentials for the model account remain governed by that account’s permissions and network settings. The optional [external Entra route](EXTERNAL_AUTH.md) has a fixed primary operation and its own authentication policy.

For teardown, first set the switch to false, deploy and verify the rollback. In a dedicated Terraform lab, removing `model_routing` then plans removal of the candidate and its operation policy. Before restoring any previous custom operation policy, review the effective policy. With incremental Bicep, retire the candidate deployment explicitly, then remove the dedicated operation policy once the backend is gone. Keep `modelRouting` out of subsequent parameter files to prevent recreation. [Base starter teardown](README.md#adopt-or-remove)

## Local evidence

From the starter directory, run the existing paired infrastructure checks and the routing regression:

```sh
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform validate
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
pwsh -NoProfile -File tests/test-model-routing.ps1
```

Eight Terraform mock-plan cases and six Bicep deployment snapshots passed across the gateway modes. The snapshots include both new variants enabled together. The PowerShell test compiles the C# conditions and query-version expression from the checked-in XML, then exercises six staged, selected, control and rejected requests using local context objects. APIM policy import, real subscription resolution, regional capacity and backend traffic require an Azure environment. [Routing regression](tests/test-model-routing.ps1) · [APIM rewrite semantics](https://learn.microsoft.com/en-us/azure/api-management/rewrite-uri-policy)
