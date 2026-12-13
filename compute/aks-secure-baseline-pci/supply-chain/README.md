# Scan and admit AKS release images by digest

An Azure Pipelines build publishes a single Linux image manifest to a private quarantine registry. An independently federated promotion identity runs Trivy against that exact digest. HIGH or CRITICAL vulnerability and secret findings fail the job. ORAS copies the successful manifest into a separate approved registry and verifies the destination digest before the pipeline adds the reference to a Kubernetes approval ConfigMap. A native validating admission policy checks every application, init and ephemeral container in the protected namespace. [Architecture Center DevSecOps on AKS](https://learn.microsoft.com/azure/architecture/guide/devsecops/devsecops-on-aks), [Kubernetes validating admission policy](https://kubernetes.io/docs/reference/access-authn-authz/validating-admission-policy/)

## Provision and authorize

1. Choose [Terraform](terraform/main.tf) or [Bicep](bicep/main.bicep). Supply an existing resource group, a dedicated private endpoint subnet, the ID of the `privatelink.azurecr.io` private DNS zone linked to the cluster and runner networks, an existing Log Analytics workspace, and the AKS kubelet managed identity's object ID. Reserve a unique registry name prefix. Both private registry endpoints use DNS zone groups to populate registry and data endpoint records. [ACR Private Link](https://learn.microsoft.com/azure/container-registry/container-registry-private-link)
2. Configure separate Azure DevOps workload identity federation connections for the build and promotion identities. Use the exact issuer and subject supplied by Azure DevOps for each connection. The IaC provisions the managed identities, federated credentials, private Premium registries and audit diagnostics. Use the output client IDs in the corresponding service connections. The build identity can push to quarantine. The promoter reads quarantine and writes to the approved registry. Kubelet can only pull from the approved registry within this deployment. The example uses classic registry-scoped role assignments and disables registry admin credentials.
3. As the cluster administrator, apply the admission resources once on an AKS cluster that supports `admissionregistration.k8s.io/v1` ValidatingAdmissionPolicy (Kubernetes 1.30+). Bind the promotion identity's authenticated Kubernetes subject to the narrow Role. Give the promotion connection the Azure Kubernetes Service Cluster User Role on the cluster so it can obtain user credentials. Verify those bindings using its own connection. Grant workload teams deployment rights only in `secure-release`. Platform administrators own the namespaces, bindings and policies.

   ```bash
   kubectl apply -f admission.yaml
   kubectl -n artifact-trust create rolebinding azure-promoter \
     --role=approve-scanned-digest --user="$PROMOTER_KUBERNETES_USERNAME"
   kubectl -n artifact-trust auth can-i patch configmap/approved-images
   ```

4. Create the pipeline from `azure-pipelines.yml`, authorize the two connections and protect the `main` branch, pipeline source, private runner pool and `aks-image-promotion` environment. Set the `aks-supply-chain` variable group values `quarantineName`, `quarantineHost`, `approvedName`, `approvedHost`, `clusterGroup` and `clusterName` from the deployment and target. Use Linux AMD64 agents with Azure CLI, kubelogin, kubectl, jq, Python, curl, tar and Docker. The runner must resolve both private registry endpoints and reach AKS, the signed Alpine package repository, pinned tool releases and the vulnerability database. The scan script verifies the downloaded Trivy and ORAS release archive checksums.

## Operate and test

PR validation uses a Microsoft-hosted agent. Configure separate ephemeral private build and promotion pools. Apply Azure DevOps branch-control checks directly to the connections, private pools and promotion environment to restrict their use to the protected branch. Set up the normal Azure Repos build-validation branch policy when running from Azure Repos.

Deploy the approved reference printed by `scan-promote.py` in `secure-release`, including its full `@sha256:` digest. The approval key is the digest and the value is the full approved repository reference. A failed copy or failed ConfigMap update can be retried with the same digest. Remove a digest from the approval ConfigMap to deny new Pods that request it. Existing Pods continue running until rotated. Rescan deployed images when the vulnerability database or application changes. Retain only approved releases needed within the ConfigMap size limit, and store longer-lived audit evidence separately. Restrict access to scan reports because real findings can contain sensitive information.

The chart-independent sample application rebuilds with Alpine's signed package updates so the policy evaluates the packages actually shipped. Submit builds to CI to refresh the image. The promotion script accepts concrete platform manifests, so a multi-architecture index requires separate per-platform verification and publication controls.

Run `terraform test` in the initialized Terraform directory and `python tests/check_access.py` with Bicep CLI. On a disposable kind cluster with the two fixture namespace names free, use Docker, kubectl, kind, Trivy 0.77.0 and ORAS 1.4.0. The test downloads the current vulnerability database if needed.

```bash
python tests/verify_supply_chain.py --kubeconfig /tmp/kind-config --cache-dir /tmp/trivy-cache
```

The verification scans an actual Alpine application, exercises a harmless synthetic secret finding, proves that its manifest never reaches the approved registry, and compares the exact digest in the Kubernetes allowlist. It runs the admitted HTTP workload and checks rejection of a tag, a quarantine reference and an unauthorized init container. A restricted service account exercises the promoter's Kubernetes permissions. Azure DevOps federation, private DNS, kubelet pulls on AKS, Entra authorization and Azure diagnostic ingestion need a connected acceptance run.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus (test example)**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $3.81 | $115.98 | $1,391.82 |
| Including example usage | $3.81 | $116.02 | $1,392.30 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
