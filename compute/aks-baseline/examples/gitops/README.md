# Pull-based application delivery to AKS

Flux watches one protected Git branch and reconciles two Kustomize overlays. Staging and production each have a namespace, a release page and a service. The base pins the web server image by digest. Changing an overlay’s `index.html` creates a content-addressed ConfigMap and rolls the deployment. Reverting the production release commit restores the previous content. [Architecture Center GitOps for AKS](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gitops-aks/gitops-blueprint-aks)

## Configure AKS

Use an existing managed-identity AKS cluster, including the one created by the parent starter. Publish the `config/` tree in a repository that Flux can read. Protect the branch and require review on production changes. The `terraform/` and `bicep/` entry points install the Azure-managed `microsoft.flux` extension and create a namespace-scoped Flux configuration for each environment. Use one entry point per cluster. The operator identity needs permission to deploy the extension and configuration resources, and the cluster must reach its Git origin, the Azure endpoints and the container registry. [Microsoft deployment and network prerequisites](https://learn.microsoft.com/en-us/azure/azure-arc/kubernetes/tutorial-use-gitops-flux2)

| Input | Terraform | Bicep |
| --- | --- | --- |
| Existing cluster | `cluster_id` | `clusterName` in the deployment resource group |
| Protected repository URL | `repository_url` | `repositoryUrl` |
| Branch | `branch`, default `main` | `branch`, default `main` |
| Repo-relative config directory | `configuration_path` | `configurationPath` |
| Optional Git auth secret name | `source_secret_name` | `sourceSecretName` |

By default, the configuration directory is `./compute/aks-baseline/examples/gitops/config`. Retain that path when forking the repository or set the new path in IaC. Use `delivery-staging` and `delivery-production` as the namespace names in both overlays. For private Git, create a Flux Git authentication secret with read-only access in each namespace and supply its name. Deploy the chosen IaC entry point against AKS.

Commit the staging content change, wait for the expected Git revision in the staging Flux Kustomization, then verify the running workload. Copy the accepted version to the production overlay in a separate reviewed commit. Revert that production commit to roll back independently of staging. The local test below runs each step and reads the live response from the container. The sample covers the Flux delivery path. Argo CD and image-building workflows are separate options in the source article.

## Verify with real controllers

With Docker, kind, kubectl, Flux CLI, Git, OpenSSH `ssh-keygen` and Python installed, run the following from this directory. Use a disposable cluster and a dedicated kubeconfig. The tested versions were kind 0.33.0, Kubernetes 1.35.8 and Flux 2.10.1.

```sh
kind create cluster --name flux-proof --kubeconfig /tmp/flux-proof.yaml
flux --kubeconfig /tmp/flux-proof.yaml install --version v2.10.1 --components source-controller,kustomize-controller
python tests/verify_flux.py --cluster flux-proof --kubeconfig /tmp/flux-proof.yaml
kind delete cluster --name flux-proof --kubeconfig /tmp/flux-proof.yaml
```

The fixture serves a temporary Git repository read-only over SSH on Docker’s kind network, with a fresh host key and client key. The normal Flux polling loop deploys 1.0.0 to both namespaces, stages 2.0.0, promotes it and repairs a manual replica change. A Git revert restores production 1.0.0 while staging continues serving 2.0.0. The fixture removes its namespaces and Git server. First-time pulls require registry access. Hosted AKS extension installation and connectivity to the real Git origin require Azure verification.

## Cost estimate

<!-- starter-cost:start -->
**Blocked · No priced rows · Unresolved**

No defensible subtotal is available. Missing prices are unknown.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
