# Mission-critical global HTTP ingress

One client hostname reaches the same stateless application through two ingress products. Front Door Premium normally sends uncached HTTPS traffic over Private Link to one of two independently deployable regional web apps. Each stamp also has an autoscaling WAF_v2 Application Gateway, a dedicated private endpoint for the app, private DNS, and its own workspace. No regional resource depends on the other region or the global deployment. Each isolated VNet uses the same local address range and has no peering. [Azure Architecture Center design](https://learn.microsoft.com/en-us/azure/architecture/guide/networking/global-web-applications/mission-critical-global-http-ingress)

The global parent Traffic Manager profile uses weighted routing. The nested performance profile continuously monitors both gateway endpoints using HTTPS `GET /health` with the application Host header. Each gateway independently probes its local backend. Front Door prioritizes the primary site and probes each origin with `HEAD /health`. A healthy origin needs three successes in four samples. Front Door, Application Gateway and App Service all have session affinity disabled. The application returns its role and region without storing client session data.

| Mode | DNS behavior |
| --- | --- |
| `edge` (default) | Only the Front Door endpoint is enabled. |
| `canary` | Both paths are enabled. Front Door has weight 99 and the regional path has weight 1. Recursive DNS caches affect the observed HTTP request split. |
| `gateways` | Only the nested performance profile is enabled. It selects a regional gateway using endpoint health and network proximity. |

The parent deliberately uses Always Serve for Front Door. An operator or external monitor changes the parent mode when the edge service degrades. Within either path, the configured health checks make regional failover automatic while a healthy region remains available. The parent and child advertise 30-second DNS TTLs. Existing connections, DNS caches and the service's all-endpoints-degraded behavior affect observations during an incident. [Traffic Manager monitoring](https://learn.microsoft.com/en-us/azure/traffic-manager/traffic-manager-monitoring)

## Deploy

Use two public Azure regions that support Front Door Private Link and P1v3 App Service capacity. Choose a DNS hostname you control. Obtain one publicly trusted, exportable PFX certificate with its chain for that hostname. Import it as a certificate into Key Vault. Use a same-subscription vault for Front Door. Pre-authorize the existing user-assigned identities for the profile and the two gateways to read their corresponding certificate secrets. Give the deployment principal permission to assign those identities and create/approve private endpoint connections. Keep versionless references to support certificate rotation. Confirm service access to any network-restricted vault. [Front Door certificate identity](https://learn.microsoft.com/en-us/azure/frontdoor/managed-identity) · [Application Gateway certificate identity](https://learn.microsoft.com/en-us/azure/application-gateway/key-vault-certs)

Deploy the `regional` entry point twice, with a globally unique stamp name, its region, the shared listener hostname, the regional certificate reader identity resource ID and the HTTPS secret URI. Each run creates and owns one web app, one gateway and one set of local network resources. For Bicep create a separate resource group for each stamp. Each regional output uses the same four keys in both languages.

```bash
# Repeat for the western stamp with its own resource group, name and region.
az deployment group create -g "$REGIONAL_RG" -n stamp \
  -f regional/bicep/main.bicep -p name="$STAMP" location="$LOCATION" listenerHost="$HOST" \
  certificateIdentityId="$IDENTITY_ID" certificateSecretUri="$VAULT_URL/secrets/$CERT" \
  --query properties.outputs.origin.value -o json > "$STAMP.json"
```

For Terraform, initialize `regional/terraform` and use distinct state for each region. For a local trial the following selects a named workspace. For shared deployments use each stamp's configured remote state backend.

```bash
terraform -chdir=regional/terraform init
terraform -chdir=regional/terraform workspace select -or-create "$STAMP"
terraform -chdir=regional/terraform apply -var="name=$STAMP" -var="location=$LOCATION" \
  -var="listener_host=$HOST" -var="certificate_identity_id=$IDENTITY_ID" \
  -var="certificate_secret_uri=$VAULT_URL/secrets/$CERT"
terraform -chdir=regional/terraform output -json origin > "$STAMP.json"
```

Combine the two output files as a JSON object with `primary` and `secondary` keys. Supply that object to the separate global deployment. Use a globally unique alphanumeric suffix, the same listener hostname, and the profile's own Key Vault reader identity.

```bash
jq -n --slurpfile p "$PRIMARY_STAMP.json" --slurpfile s "$SECONDARY_STAMP.json" \
  '{primary:$p[0],secondary:$s[0]}' > stamps.json
az deployment group create -g "$GLOBAL_RG" -n ingress -f global/bicep/main.bicep \
  -p nameSuffix="$SUFFIX" listenerHost="$HOST" certificateIdentityId="$EDGE_IDENTITY_ID" \
  certificateResourceId="$VAULT_ARM_ID/secrets/$CERT" stampInputs=@stamps.json

# Equivalent global deployment using the separate Terraform root and state.
terraform -chdir=global/terraform init
terraform -chdir=global/terraform apply -var="name_suffix=$SUFFIX" -var="listener_host=$HOST" \
  -var="certificate_identity_id=$EDGE_IDENTITY_ID" -var="certificate_uri=$VAULT_URL/certificates/$CERT" \
  -var="stamps=$(cat stamps.json)"
```

Review and approve the pending Front Door connection on each exact web app. The regional gateways already have separate local private endpoints. Complete the Front Door custom-domain validation using the reported token and `_dnsauth` TXT record if requested. Confirm the custom certificate, route and WAF policy are associated before adding the client CNAME to the global Traffic Manager hostname returned by the deployment. Use separate names for the public client hostname and the underlying provider endpoints. [Private Link approval](https://learn.microsoft.com/en-us/azure/frontdoor/standard-premium/how-to-enable-private-link-web-app) · [Front Door domains](https://learn.microsoft.com/en-us/azure/frontdoor/domain)

## Verify traffic and recovery

1. Test both gateways individually using `curl --resolve "$HOST:443:$REGIONAL_PUBLIC_IP" "https://$HOST/"`. Each must return its own stamp. Test the Front Door path with `curl --connect-to "$HOST:443:$EDGE_HOST:443" "https://$HOST/"`. Verify TLS against the shared public hostname. Test `/waf-check` on all three paths and confirm a 403 and matching WAF log. Direct public access to each web app must be denied.
2. From an isolated deployment, set `ORIGIN_READY=false` on the primary web app. Keep using the same client cookie when requesting the shared hostname. The global edge should eventually return the secondary marker. Its uncached JSON response carries `Cache-Control: no-store`. Restore `ORIGIN_READY=true`, wait for health to recover and check the primary becomes eligible again.
3. Before switching DNS, confirm both regional gateway targets are online. Enter `canary`, then `gateways`. In an incident, enable and verify the alternate path before disabling the current path. Exercise loss and recovery of one regional origin through the gateway path and confirm the surviving region serves the same cookie-bearing request. Record DNS answers, timestamps and both logs. Return via `canary` to `edge` and reconcile the selected mode with the global deployment configuration.
4. Exercise certificate rotation, private connectivity, WAF enforcement, gateway autoscale and real edge/recursive DNS convergence with the operator's subscriptions, DNS and certificate material. Run regional changes independently to confirm one stamp can be serviced while the other serves requests.

For credential-free verification from the repository root, run the Terraform schema and full-plan tests for both roots and evaluate both Bicep templates. The Bicep check deploys neither product. It evaluates the predicted regional and global graphs, then runs the actual Node workload twice on loopback to exercise readiness, stateless cookies and origin recovery.

```bash
python scripts/audit-terraform.py --root networking/front-door-private-link/mission-critical-http/regional/terraform \
  --root networking/front-door-private-link/mission-critical-http/global/terraform --output http-audit.json
python networking/front-door-private-link/mission-critical-http/tests/check_ingress.py
```
