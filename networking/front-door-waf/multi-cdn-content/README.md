# Mission-critical delivery of versioned assets

A dedicated asset hostname spans Azure Front Door Premium and Amazon CloudFront. Each CDN has an independent cache, a prevention or blocking WAF policy, a certificate for the same public hostname and both Azure regional origins. Azure Traffic Manager selects the CDN using weighted DNS. CloudFront is deployed as a separate AWS CloudFormation stack. An Azure region or Front Door failure can exercise different recovery paths. Both CDNs still depend on Azure for cache misses and uncached responses. [Azure Architecture Center design](https://learn.microsoft.com/en-us/azure/architecture/guide/networking/global-web-applications/mission-critical-content-delivery)

| Request | Behavior on both CDNs |
| --- | --- |
| `GET /manifest.json` | Uncached release identity, SHA-256 and asset URL. |
| `GET /assets/<sha256>.js` | Identical bytes in either region, versioned by content. The cache key ignores query strings. Origin grants a shared-cache TTL of one day. Both releases remain addressable. |
| `GET /health` | Uncached readiness. A disabled origin returns 503 for all requests. |
| `GET /waf-check` | A benign acceptance request blocked by each CDN's WAF. |

Both Azure web apps serve only these public, read-only sample assets. Front Door uses an approved Private Link connection to each app. CloudFront uses their public HTTPS origin hostnames and a primary/secondary origin group with failover on 500, 502, 503 or 504. The public origin endpoints serve exactly the same asset content directly. Do not place private data or authenticated APIs on this dedicated origin. Unknown objects return 404, and the alternate has zero error-cache TTL. [Front Door cache semantics](https://learn.microsoft.com/en-us/azure/frontdoor/front-door-caching) · [CloudFront origin failover](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/high_availability_origin_failover.html)

## Deploy

You need Azure and AWS subscriptions/accounts, control of a dedicated asset DNS name, two supported App Service and Front Door Private Link regions, a publicly trusted certificate in Key Vault for Front Door, and an issued ACM certificate in us-east-1 for the same hostname. Pre-authorize a user-assigned identity to read the backing Key Vault secret and assign that identity to the Front Door profile. The AWS stack includes CloudFront, cache policies and a CloudFront-scoped AWS WAF web ACL. Each cloud bills its own edge traffic, WAF and supporting services. [Front Door certificate access](https://learn.microsoft.com/en-us/azure/frontdoor/managed-identity) · [CloudFront certificate requirements](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/cnames-and-https-requirements.html)

1. Deploy one Azure entry point in the default `edge` mode with `release=v1`. Terraform creates its own resource group. Bicep takes an existing resource group. Use a globally unique 3–15 character suffix. Preserve the same Azure inputs and state for subsequent mode and release changes.

   ```bash
   terraform -chdir=terraform init
   terraform -chdir=terraform apply -var="name_suffix=$SUFFIX" -var="listener_host=$ASSET_HOST" \
     -var="certificate_identity_id=$EDGE_IDENTITY_ID" -var="certificate_uri=$VAULT_URL/certificates/$CERT"
   terraform -chdir=terraform output -json origins > origins.json

   # Equivalent Bicep entry point
   az deployment group create -g "$RG" -n assets -f bicep/main.bicep -p nameSuffix="$SUFFIX" \
     listenerHost="$ASSET_HOST" certificateIdentityId="$EDGE_IDENTITY_ID" \
     certificateResourceId="$VAULT_ARM_ID/secrets/$CERT" --query properties.outputs.originsByRole.value -o json > origins.json
   ```

2. Review and approve the expected pending Front Door Private Link connection on each web app. Complete Front Door custom domain validation using its TXT token where required and confirm TLS, both enabled origins, and the WAF association. Each origin's `/manifest.json` must identify the same release and digest.

3. Deploy the independent distribution in us-east-1. Use the regional origin hostnames from Azure. CloudFront forwards the origin hostname for backend TLS. Keep the public asset hostname on the viewer certificate and CDN alias.

   ```bash
   aws cloudformation deploy --region us-east-1 --stack-name "$AWS_STACK" --template-file cloudfront/stack.json \
     --parameter-overrides "AssetHostname=$ASSET_HOST" "CertificateArn=$ACM_CERT_ARN" \
     "PrimaryOrigin=$(jq -r .primary origins.json)" "SecondaryOrigin=$(jq -r .secondary origins.json)"
   aws cloudformation describe-stacks --region us-east-1 --stack-name "$AWS_STACK" \
     --query 'Stacks[0].Outputs[?OutputKey==`DistributionHostname`].OutputValue' --output text
   ```

4. Once the distribution is deployed, supply its hostname as `alternative_host` or `alternativeHost` to the Azure entry point. Point the public asset CNAME to the reported Traffic Manager hostname once both certificates and CDN aliases are ready. Both endpoints use Always Serve, so an external health monitor or operator must initiate a CDN switch. `canary` gives Front Door weight 99 and CloudFront weight 1. `cloudfront` sends future DNS answers to CloudFront only. Enter canary before withdrawing the serving path. Recursive DNS caching and existing client connections affect measured traffic shifts. Keep both CDNs provisioned during failback.

## Exercise release and failover

Use `curl --connect-to "$ASSET_HOST:443:$CDN_HOST:443" "https://$ASSET_HOST/manifest.json"` for each underlying provider hostname before changing public DNS. Fetch the returned asset URL twice and verify its SHA-256. Inspect `X-Cache`, `Age`, `ETag`, the issuer/SAN, and WAF response for each path. A warmed CDN can serve immutable assets during origin loss. A cold cache and an uncached manifest need an available origin. Observe cold-origin load and the actual edge locations during a canary or cutover.

In a test deployment, mark the primary app `ORIGIN_READY=false`. Confirm a cold alternate CDN can retrieve the existing asset from the secondary and that the manifest changes its `X-Origin-Region`. Restore the primary. Deploy `release=v2` to both web apps. Both immutable objects are included in each build, so a rolling release keeps the old asset addressable while manifests transition. Verify the new digest through both edges and re-fetch the original path. A real release should publish new object bytes everywhere before changing the manifest and retain older objects through their cache/client lifetime. Check carrier DNS, TLS validation, WAF enforcement, managed edge convergence and cache fill capacity in the two accounts.

## Verify locally

From the repository root, the Terraform test uses full AzureRM-schema mock plans and the Bicep test evaluates the actual routes, origins, certificates and mode transitions. The CloudFormation checker verifies that both behavior policies point at both real origin parameters. The Docker drill runs two independent NGINX caches with two instances of the shipped Node origin. It exercises a warm hit, cross-query cache keys, cold standby fill after primary failure, uncached release change, two immutable versions and failback. Containers use a private bridge with loopback-only published ports. The test removes its containers and network on exit. Pinned Node and NGINX images must be accessible to Docker.

```bash
python scripts/audit-terraform.py --root networking/front-door-waf/multi-cdn-content/terraform --output content-audit.json
cfn-lint -r us-east-1 -t networking/front-door-waf/multi-cdn-content/cloudfront/stack.json
python networking/front-door-waf/multi-cdn-content/tests/check_content.py
```

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · Global, eastus2, westus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $18.30 | $556.66 | $6,679.92 |
| Including example usage | $18.79 | $571.46 | $6,857.46 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
