# Promote a reviewed API Management configuration

Manage a single HTTP API named `release-check` across source, test and production APIM services. Both an extract-first change and a change authored in Git pass through the same required review, target preview, promotion and gateway checks. The sample API requires an APIM subscription key and returns a synthetic JSON status from its policy. The Terraform and Bicep options grant access to an **existing APIM service** in the starter’s resource group. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/automated-api-deployments-apiops) · [CLI v1.0.5](https://github.com/Azure/apiops-cli/tree/v1.0.5)

## Run locally

From this directory, install Node.js 22 or later and Python 3.10 or later. The pipelines use Node 24 and Python 3.12. The lockfile pins the Microsoft CLI and its dependencies. Microsoft archived the older `Azure/apiops` extractor and publisher in November 2026. Upgrade this starter against the unified `@azure-tools/apiops-cli` package and rerun its transport tests. [Upstream transition notice](https://github.com/Azure/apiops)

```bash
npm ci --ignore-scripts --no-audit --no-fund
python -m pip install -r requirements.txt
python workflow.py review
python -m unittest discover -s tests -v
```

The tests run the installed CLI for extract, dry-run and publish against an in-process ARM HTTP fixture. They inspect the collected API import and XML policy bodies for each target and reject writes during preview. They also check the immutable-commit pipeline gates, missing authentication, incompatible contract changes, unknown artifacts and incorrect target overrides. The local probes exercise Python gateway-check logic. The deployed gateway enforces subscriptions and executes the policy during live acceptance.

## Configure Azure access

Use separate APIM services and federated principals for source, test and production. Reserve `release-check` and its path for this release process. An APIM API import can replace operations. Review the current API and use the extraction procedure before adopting any existing API. This sample supports one revision and one operation. Scope any test subscription key to the intended API and keep it in the secured target variable group.

The [Terraform grant](../../terraform/apiops.tf) in the existing application root and the [Bicep grant](../../bicep/apiops-access.bicep) use the same permissions. In the root Terraform variables, set the following for the source. In each target’s independent state, use its own service and principal and set `mode = "publish"`.

```hcl
apiops_access = {
  service_name = "example-source-apim"
  principal_id = "00000000-0000-4000-8000-000000000001"
  mode         = "extract"
}
```

For Bicep, set the main template’s optional `apiopsAccess` object with `serviceName`, `principalId` and `mode`. The scope must contain the referenced APIM service. To grant access without creating the existing App Service and SQL stack, deploy just the Bicep access module at the APIM resource group:

```bash
az deployment group what-if -g "$APIM_GROUP" -f ../../bicep/apiops-access.bicep \
  -p serviceName="$APIM_SERVICE" principalId="$PIPELINE_OBJECT_ID" mode=publish
```

The source principal has Reader at the service. The publisher has Reader plus a custom role for API, operation and API policy writes at its target service. A second custom role grants only `Microsoft.Resources/subscriptions/resourceGroups/read` on the parent group because the CLI checks the group before publishing. Use the **principal object ID** when configuring RBAC. The infrastructure operator needs permission to create custom roles and assignments. The publisher's permissions apply to APIs in the target service, so prefer dedicated services or an explicitly approved shared-service administration boundary. Protect its Azure DevOps service connection with required templates, branch control and restricted pipeline access. [Azure API Management RBAC](https://learn.microsoft.com/en-us/azure/api-management/api-management-role-based-access-control) · [CLI preflight](https://github.com/Azure/apiops-cli/blob/v1.0.5/src/clients/apim-client.ts)

## Extract and review changes

1. From a clean branch, sign in as the authorized source reader. Set `APIM_SUBSCRIPTION` to its subscription GUID, `APIM_GROUP` to its resource group, and `APIM_SERVICE` to its APIM service name. For an Azure CLI login set `AZURE_TOKEN_CREDENTIALS=AzureCliCredential`. Keep the CLI test preload confined to the test process.
2. Run `python workflow.py extract --directory <empty-directory>`. Compare the extracted `apis/release-check` tree with [the version in Git](artifacts/apis/release-check/). Copy the reviewed differences into the branch, or author the same files directly. The [filter](filter.yaml) selects the whole sample API, excludes other resource collections and disables transitive inclusion. An operation sub-filter in CLI 1.0.5 can suppress OpenAPI import during publish. The local transport tests check that the full approved specification reaches ARM.
3. Run `python workflow.py review` and the tests. Review the policy, metadata and specification diff for contract changes, secrets, environment-specific IDs and sensitive service details. If the source contains unrelated operations, policies, revisions or artifacts, investigate the ownership split before adoption. Sample validations cover this API's route, method, authentication and response contract. Extend them deliberately when changing the contract.
4. Register [review-pipeline.yml](review-pipeline.yml) as a required build-validation policy on the Azure Repos protected branch. Require owner review and restrict direct pushes. Keep credentials and deployment service connections out of the review pipeline. Merge the approved change and record the commit and PR.

## Promote and reconcile

Register [promote-pipeline.yml](promote-pipeline.yml). Configure the service connections `apiops-test-publisher` and `apiops-production-publisher` with workload identity federation. Give the authorized pipeline use of target-specific variable groups `apiops-test-target` and `apiops-production-target`, each containing `APIM_GROUP`, `APIM_SERVICE`, `APIM_SUBSCRIPTION` and a **secret** `APIM_TEST_KEY`. Create Azure DevOps environments `apiops-test` and `apiops-production`. Configure an exclusive lock at each environment and a production-approver check outside the repository. Configure service-connection branch control to permit protected main only. [Environment approvals and locks](https://learn.microsoft.com/en-us/azure/devops/pipelines/process/approvals)

Queue the reviewed main commit. The test stage previews that commit with the [test override](test.yaml), checks it out again under the environment lock, repeats preview, publishes, probes a denied request and a successful authenticated request, and extracts the target into the agent’s temporary directory for comparison. Only a successful test stage permits the production preview. The production approval and release use the same commit and the [production override](production.yaml). The signed-in service connection’s subscription must match the target group configuration. Retain the successful build SHA, target preview, gate decisions and probe results with the release. The current CLI preview enumerates planned writes and can list PUTs for existing resources. Reconciliation checks the contracted behavior and the environment-specific display name.

Run a live rehearsal in a dedicated target to verify private connectivity from the agent if applicable, RBAC propagation, APIM subscription enforcement and pipeline checks. The smoke test uses the default Azure public cloud gateway hostname with trusted TLS. Custom domains, host-specific headers and private DNS require the corresponding runner configuration and an adjusted smoke endpoint. A failed probe stops further promotion. Revert the change in Git and promote the reviewed revert to restore a prior configuration. The pipeline omits bulk deletion. Removing an API from the service requires a separate, reviewed decommission.

APIOps uses existing services. Azure can charge for APIM capacity, traffic and agent execution. Deploying the parent application templates can also create App Service, SQL, monitoring and other chargeable resources. Preview both IaC variants before use. For dedicated cleanup, retire the sample API and test subscription through their owning process, disable the pipelines, revoke the pipeline assignments, then remove unused custom role definitions. Terraform tracks grant removal in state. For Bicep incremental deployments, remove owned assignments explicitly. Preserve shared services and subscriptions.

From the parent starter, `terraform -chdir=terraform init -backend=false`, `terraform -chdir=terraform validate` and `terraform -chdir=terraform test` check the Azure-side grants using mock providers. `python bicep/tests/validate.py --bicep bicep` compiles the original entry and evaluates read-only and publishing role assignments. The optional grants default off in both roots.
