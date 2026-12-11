# Application Gateway in front of Azure Firewall

This profile implements the public HTTP packet path from Microsoft's Application Gateway and Azure Firewall comparison. It uses a public WAF_v2 listener, Azure Firewall Standard network rules and a private Ubuntu 24.04 VM serving one static page. The VM starts its HTTP service with cloud-init and the Python installation in the image. Use synthetic requests on this plaintext example. An HTTPS rollout requires a listener certificate, trusted backend TLS and its own health checks. [Microsoft architecture and packet walk](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/firewall-application-gateway#application-gateway-in-front-of-azure-firewall)

| Hop | How the request or response travels |
| --- | --- |
| Client to WAF | The client's request arrives on the public gateway listener. The WAF blocks request URIs beginning with `/blocked` and checks other requests against OWASP 3.2. |
| Gateway to backend | Gateway instances in `10.0.1.0/24` connect to `10.0.3.4:80`. A route for `10.0.3.0/24` sends the packet to the firewall's assigned private address on `10.0.2.0/26`. The gateway retains its platform route to the internet. |
| Firewall to VM | The network rule permits TCP 80 from the gateway subnet to this VM. The backend NSG allows that same flow and denies other inbound traffic. The private VM has no public IP. |
| VM to gateway | The backend subnet has a route for `10.0.1.0/24` to the same firewall. The network rule preserves the gateway's private source on the forward leg. The firewall tracks the established connection and the gateway replies to the client. Internet-bound backend traffic follows the default route to the firewall. |

## Deploy the inspected profile

Use a dedicated resource group or review your existing gateway, WAF policy, subnets, CIDRs, routes and backend pool before adoption. Set the environment and region to ones with quota for Application Gateway WAF_v2, Azure Firewall Standard, Standard public IPs and a Standard_B2s VM. The gateway, firewall and VM incur charges while provisioned.

For native Terraform, use Terraform 1.11 or later and set `ARM_SUBSCRIPTION_ID`. From the starter directory, provide **your RSA public key** when planning. The saved plan includes the inspected backend resources.

```bash
export TF_VAR_inspected_backend_ssh_public_key="$(cat ~/.ssh/id_rsa.pub)"
terraform -chdir=terraform init
terraform -chdir=terraform plan -out=inspected.tfplan
terraform -chdir=terraform apply inspected.tfplan
gateway_ip=$(terraform -chdir=terraform output -raw gateway_public_ip)
RESOURCE_GROUP=$(terraform -chdir=terraform output -raw resource_group_name)
```

For Bicep, select the target subscription and use an existing resource group. Set `RESOURCE_GROUP` below. To use the AVM WAF policy, select `AVM_Bicep/main.bicep` as the template.

```bash
gateway_ip=$(az deployment group create --resource-group "$RESOURCE_GROUP" \
  --template-file bicep/main.bicep --name inspected-backend \
  --parameters environment=dev inspectedBackendSshPublicKey="$(cat ~/.ssh/id_rsa.pub)" \
  --query properties.outputs.gatewayPublicIp.value -o tsv)
```

The existing AVM Terraform variant covers the standalone gateway. Use native Terraform for this profile.

## Verify the path

From the starter directory, run `terraform -chdir=terraform test` after initialization. From the repository root, run `python networking/application-gateway-v2/tests/check_inspected_path.py --bicep bicep` with Bicep CLI 0.49.2. Two Terraform mock plans cover the standalone and inspected modes. The Bicep test evaluates both modes for the native and AVM templates. It follows the gateway and backend subnet bindings, verifies both next hops reference the firewall, and checks allowed and denied examples against the declared rules.

In Azure, wait for the backend to report healthy, then send both requests. The root should return HTTP 200 and `Azure Firewall inspected backend`. The blocked path should return HTTP 403.

```bash
az network application-gateway show-backend-health \
  --resource-group "$RESOURCE_GROUP" --name appgw-dev --output table
curl -i "http://$gateway_ip/"
curl -i "http://$gateway_ip/blocked"
az network nic show-effective-route-table --resource-group "$RESOURCE_GROUP" \
  --name nic-appgw-backend-dev --output table
```

Match the backend NIC's routes for the gateway subnet and the default route to the firewall's actual private IP. In a telemetry-enabled target, confirm the WAF block and the firewall's TCP 80 allow for a request from the gateway subnet. A request denied at the WAF ends there. Enable the firewall's network-rule diagnostic category in the target workspace to observe forwarding. Confirm VM access, effective routes and receipt of the page with the deployed resources before using the design for an application.

For an existing deployment, removing the public-key input from Terraform plans removal of the optional firewall, VM and routes. Inspect that plan before applying. An incremental Bicep deployment can retain resources created by an earlier deployment. Drain the backend and review its resource and subnet dependencies before retiring the profile.
