# Foundry chat in an Azure landing zone

This companion deploys a private Linux App Service that authenticates users with Microsoft Entra ID and calls one published Foundry Agent Application using its own user-assigned managed identity. Both templates publish a numbered prompt-agent version from a prepared private Foundry project. The templates assign Foundry User at the published application's ARM ID, grant registry pull on the workload registry and grant secret read on the single App Service login secret. The Flask app sends one stateless Responses request per question and returns the answer to the authenticated user. [Reference architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/baseline-microsoft-foundry-landing-zone) · [Published Agent Applications and authorization](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/agent-applications) · [Foundry User role](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/ai-machine-learning)

## Prepare the environment

| Owner | Resources to supply |
| --- | --- |
| Connectivity team | A spoke connected to the hub, approved firewall egress and DNS forwarding, the App Service integration subnet delegated to `Microsoft.Web/serverFarms`, an undelegated private endpoint subnet and the separate Foundry injection subnet delegated to `Microsoft.App/environments`. Associate the web subnet with a default route to the platform firewall. Supply the four private DNS zone ARM IDs from the connectivity subscription. The template adds endpoint zone groups. The connectivity team manages zone links, forwarding and records shared with other workloads. |
| Foundry workload team | A private `AIServices` account with local authentication disabled, a working Standard Agent Service project with private Storage, Cosmos DB and Search dependencies, a model deployment with quota and a registered, numbered prompt-agent version. The account, project and model are workload-owned. Check regional capacity and select the exact name and version to publish. |
| Application team | A Linux Premium App Service plan in the same workload group, region and spoke region, a reachably private ACR using traditional registry RBAC, a reachable RBAC-enabled Key Vault, an existing login secret and an Entra application with Web redirect URI `https://<site>.azurewebsites.net/.auth/login/aad/callback`. For custom ingress register the actual callback hostname, configure the site's hostname and preserve it at the gateway. Require user assignment on the enterprise application if sign-in is restricted to named users or groups. |
| Operators | The workload deployment principal can create role assignments at the Agent Application, registry and secret scopes, join the vended subnets and join the platform DNS zones. Supply a Log Analytics workspace. The landing-zone operator provisions the WAF/Application Gateway, monitoring policies and three-zone plan capacity described by the article. |

Configure private DNS resolution for the registry and vault in addition to the four zone IDs supplied to the templates. From the workload and deployment networks resolve the registry login and data endpoints, vault, account, site and SCM hostnames. Check the Foundry dependencies and allowed egress from each delegated subnet. A gateway using this private site needs a matching HTTPS host header and a health probe that permits the expected unauthenticated redirect. [Foundry private networking](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/virtual-networks) · [App Service private endpoints](https://learn.microsoft.com/en-us/azure/app-service/overview-private-endpoint) · [App Service VNet routing](https://learn.microsoft.com/en-us/azure/app-service/configure-vnet-integration-routing)

## Check the vended spoke

Copy [the sample settings](terraform/example.tfvars.json) to `workload.tfvars.json` and replace the names, ARM IDs, Entra registration client ID, version and image digest. Prepare an `exports` directory. Run these read-only Azure CLI commands with the IDs for the selected account, its injection subnet, the web integration subnet, the endpoint subnet and the route table associated with the web integration subnet. The checker matches the account and subnet IDs to the deployment inputs, confirms injection, validates the delegations and checks the IPv4 route to a virtual appliance.

```bash
mkdir -p exports
az resource show --ids "$ACCOUNT_ID" --api-version 2025-12-01 -o json > exports/account.json
az resource show --ids "$INTEGRATION_SUBNET_ID" --api-version 2024-05-01 -o json > exports/integration.json
az resource show --ids "$ENDPOINT_SUBNET_ID" --api-version 2024-05-01 -o json > exports/endpoints.json
az resource show --ids "$AGENT_SUBNET_ID" --api-version 2024-05-01 -o json > exports/agent.json
az resource show --ids "$WEB_ROUTE_TABLE_ID" --api-version 2024-05-01 -o json > exports/route-table.json
python network.py workload.tfvars.json exports
```

## Preview and release

Build [the chat image](app/Dockerfile) and publish it to the workload registry under `landing-chat` using the team's release pipeline. Enter the resulting OCI manifest digest, including `sha256:`, in the inputs. Use either of these previews from this directory.

```bash
terraform -chdir=terraform init
terraform -chdir=terraform plan -var-file=../workload.tfvars.json

# Copy bicep/main.bicepparam alongside main.bicep and replace the sample values.
az deployment group what-if -g "$WORKLOAD_RG" --parameters bicep/workload.bicepparam
```

Terraform looks up the workload group by name and Bicep targets the specified existing group. Set the Bicep `location` to the plan and spoke region if it differs from the resource group's location. For an approved Foundry account endpoint already reachable from the spoke, set `create_foundry_endpoint = false` in Terraform or `createFoundryEndpoint = false` in Bicep. This retains its existing DNS registration and still creates the App Service endpoint. Select one owner for each application, endpoint and role assignment. Use a dedicated state and import existing resources before planning ownership changes. Deploy through the workload release process after reviewing the preview.

## Verify access

From a client on the approved network, open the site's HTTPS URL, sign in and submit a non-sensitive question. Check the deployment state is `Running` and the response contains agent output. The UI never accepts a project, application or identity selector from the browser. Confirm the endpoint resolves to its approved private IP from the requesting workload. The probe included in the image uses the host's managed identity and makes one billable agent request when authorized.

| Host | Command inside the image | Expected result |
| --- | --- | --- |
| Chat site | `python /app/probe.py --expect 200` | The assigned workload identity receives a text response. |
| Separate private control App Service | `python /app/probe.py --expect 403` | A different attached identity on the same working network receives HTTP 403. |

On the control host set `AZURE_CLIENT_ID` to its own attached identity and `FOUNDRY_APPLICATION` to the same endpoint. Give that host the registry access required to start the image. Check that its principal has no inherited Foundry invocation grant on the account, project, resource group or subscription. Route both hosts through the same DNS and firewall path. Record the assignment scope, both principal object IDs, status codes and UTC time after RBAC propagation. Use an approved in-container runner for the probe. The image starts Gunicorn as UID 65532 and has no SSH daemon.

## Local evidence

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform test
python bicep/tests/validate.py --bicep bicep
python tests/test_network.py
docker build -t landing-chat:local app
docker run --rm --network none -e PYTHONPATH=/app -v "$PWD/tests:/proof:ro" \
  --entrypoint python landing-chat:local /proof/test_identity.py
```

The Terraform provider mocks and Bicep deployment snapshots cover the agent version, application-scoped grant, assigned identity, private site and endpoints, central DNS groups and invalid inputs. The network fixture accepts the expected hub route and rejects a public account, missing injection, incorrect subnet delegation or size, and missing firewall route. The container test uses the real Azure Identity client against a loopback App Service identity fixture and a TLS Responses server that validates signed JWTs. It exercises allowed and denied callers, sibling-application denial, an invalid token audience, anonymous web access and an authenticated chat turn. An air-gapped build can supply Linux/Alpine wheels in a temporary build context at `wheels/` and pass `--build-arg PIP_NO_INDEX=1 --build-arg PIP_FIND_LINKS=file:///context/wheels`. Host sign-in, real model output, Azure RBAC propagation, private DNS, gateway health and zone failover require the target deployment.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $0.48 | $14.60 | $175.20 |
| Including example usage | $0.48 | $14.64 | $175.68 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
