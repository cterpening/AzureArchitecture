# Review and apply a signed infrastructure change

The Azure Pipelines example deploys a private storage account and its diagnostic setting using [Terraform](terraform/main.tf) or [Bicep](bicep/main.bicep). Each environment produces its own plan, runs the same versioned policy and requires approval before a separate identity can sign the release. Production starts after the staging apply succeeds. The signed manifest binds the target resource group, environment, source revision, Azure DevOps run, policy hash and exact deployment files. [Architecture Center DevSecOps for infrastructure as code](https://learn.microsoft.com/azure/architecture/solution-ideas/articles/devsecops-infrastructure-as-code)

| Engine | Evidence available to the approver | Apply behavior |
| --- | --- | --- |
| Terraform | Binary saved plan, a human-readable rendering and a manifest listing the planned addresses and actions | Rechecks the RSA signature and recomputes the rendering and policy decision from the actual binary. Applies that binary with Terraform's backend lock and stale-state check. |
| Bicep | Compiled ARM template, fixed parameter file, full Azure what-if and the manifest of resource changes | Rechecks the signature and payload hashes. Runs a fresh full-resource what-if in the approved resource group and compares it with the reviewed changes before issuing the incremental deployment. |

The policy allows the storage account and diagnostic setting, denies replacements and deletions, and requires known values for private networking, anonymous blob access, TLS and account key settings. Bicep's what-if and ARM create are separate Azure operations. A target change between them remains possible. Use an exclusive Azure DevOps environment lock and restrict independent writers. Terraform also needs exclusive ownership of its environment's state. [Azure what-if](https://learn.microsoft.com/azure/azure-resource-manager/templates/deploy-what-if), [Terraform saved plans](https://developer.hashicorp.com/terraform/cli/commands/plan#out-filename)

## Configure Azure DevOps

1. Create the pipeline from `azure-pipelines.yml`. Select `terraform` or `arm`. Use a fresh deployment or the same engine that already owns the target resources. Set up branch protection and branch-control checks on the pipeline's variable groups, service connections, private agent pools and environments. Reserve separate trusted, ephemeral Linux pools named `reviewed-plan-agents`, `reviewed-signing-agents` and `reviewed-deployment-agents`. Install Terraform 1.13.5, Bicep 0.49.2, Python 3, OpenSSL, jq and Azure CLI. The Terraform dependency lock contains HashiCorp-signed AzureRM package checksums for Linux and Windows AMD64.
2. Create `reviewed-infrastructure-staging` and `reviewed-infrastructure-production` variable groups. Set `subscriptionId`, `resourceGroup`, `location`, globally unique `storageName`, existing Log Analytics `workspaceId`, and the RSA Key Vault `reviewKeyVersionUri` for that environment. Terraform also uses an existing remote state `stateAccount` and `stateContainer` with Entra data-plane access; staging and production have separate blob keys. These are protected configuration inputs external to the unsigned artifacts. Set target and state access so the runner can reach their private endpoints when applicable.
3. Create the six workload-identity-federated service connections named in `azure-pipelines.yml`. Grant each planning connection the permissions required to read resources and obtain a plan. Azure what-if requires deployment permissions on the target. Grant each signing connection permission to sign with the named versioned RSA key. Grant each apply connection only the required target, workspace, Terraform state and public-key read permissions. Keep signing and deployment authority in separate principals. Restrict all six connections to this protected pipeline. [Azure Key Vault Sign](https://learn.microsoft.com/rest/api/keyvault/keys/sign/sign), [Azure DevOps workload identity federation](https://learn.microsoft.com/azure/devops/pipelines/release/configure-workload-identity)
4. Configure approvals on `reviewed-staging-approval` and `reviewed-production-approval`. The reviewer opens the candidate artifact from that environment and run, examines the proposed resource changes, policy and target, and approves or rejects it. Configure exclusive locks on `reviewed-staging-deployment` and `reviewed-production-deployment`. Denying the approval prevents publication of a signed artifact. Signed artifacts allow deployment only through a verifier using the protected public key. Restrict artifact readers and retention. Saved Terraform plans and ARM what-if payloads can contain sensitive resource values.
5. The target storage account has public access and shared keys disabled. This example verifies its deployment through Azure's control plane. Applications consuming its data need a private endpoint, DNS and separately authorized Entra data-plane identity.

## Local verification

Run `terraform init -backend=false` and `terraform test` in `terraform/`. Run the following command from this directory with Terraform, Bicep and OpenSSL on PATH or provide their paths through `--terraform`, `--bicep` and `--openssl`.

```sh
python tests/verify_review.py
```

The test creates two independent local Terraform states and applies actual saved plans signed by a disposable RSA key. It checks failed policy, unsigned artifacts, changed payloads, edited review text, wrong targets/builds/revisions and stale state, then validates the resulting state. The local stacks use the built-in Terraform data resource and their own fixture policy. The Azure workload has a separate native provider plan test. The Bicep test compiles and snapshots the actual template, exercises its production policy, signs the digest using a Key Vault protocol fixture, and intercepts the Azure CLI's what-if and create calls to verify drift handling and the deployment arguments. Azure DevOps approval checks, service connections, cloud signing, remote state and the two live deployment APIs require a tenant acceptance run.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Example usage only · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Example usage only | $0.01 | $0.26 | $3.10 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
