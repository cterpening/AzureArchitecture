# Multitenant AKS ingress with Application Gateway for Containers

Two tenants share a private AKS cluster and a public Application Gateway for Containers frontend. Each tenant has a hostname, a TLS certificate, a namespace, a ClusterIP service and a namespaced HTTPRoute. The gateway accepts a route only from the namespace assigned to its listener. The platform owns the gateway, certificate Secrets, WAF policies and ReferenceGrants. A tenant's Microsoft Entra group can edit its existing route. [Architecture Center scenario](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/aks-agic/aks-agc)

## Azure infrastructure

Deploy [Terraform](terraform/main.tf) with `admin_group_id` or [Bicep](bicep/main.bicep) with `adminGroupId` set to the object ID of the platform administrators group. Terraform creates the resource group. Bicep uses an existing group. Use a region that supports Application Gateway for Containers. The deploying identity needs authorization to create role assignments, including in the AKS-managed node resource group. Register `Microsoft.ContainerService`, `Microsoft.Network`, `Microsoft.ServiceNetworking`, `Microsoft.ManagedIdentity`, `Microsoft.Insights` and `Microsoft.OperationalInsights` in the target subscription.

The cluster uses Azure CNI with VNet-addressed pods, Calico network policy, a private API server, Microsoft Entra authentication and disabled local accounts. The cluster identity can manage the node subnet. The ALB controller's separate identity trusts the cluster OIDC issuer and the `azure-alb-system/alb-controller-sa` service account. It has configuration rights in the application resource group, join rights via Network Contributor on the dedicated gateway subnet, and Reader in the node resource group. The platform resources include a frontend named `public`, its subnet association, logs and a prevention-mode DRS 2.1 WAF policy. [Controller prerequisites](https://learn.microsoft.com/en-us/azure/application-gateway/for-containers/quickstart-deploy-application-gateway-for-containers-alb-controller-helm) · [Bring-your-own gateway resources](https://learn.microsoft.com/en-us/azure/application-gateway/for-containers/quickstart-create-application-gateway-for-containers-byo-deployment)

## Install the controller and tenant routes

Run these commands as a platform administrator from a host that can reach the private Kubernetes API and resolve its hostname. Obtain the cluster's user credentials. Give approved tenant operators the Azure Kubernetes Service Cluster User Role on the cluster to retrieve their own credentials. Kubernetes RoleBindings independently limit what those groups can do.

1. Set `CONTROLLER_CLIENT_ID`, `GATEWAY_ID` and `WAF_ID` from the infrastructure outputs. Install the controller and wait for its CRDs and GatewayClass.

   ```sh
   helm upgrade --install alb-controller oci://mcr.microsoft.com/application-lb/charts/alb-controller \
     --version 1.13.1 --namespace alb-install --create-namespace \
     --set albController.namespace=azure-alb-system --set-string albController.podIdentity.clientID="$CONTROLLER_CLIENT_ID" --wait
   kubectl wait gatewayclass/azure-alb-external --for=condition=Accepted --timeout=5m
   ```

2. Create the platform namespace `edge-system`. In it, provision the TLS Secrets `tenant-a-tls` and `tenant-b-tls` with certificates for the corresponding tenant hostnames. Certificates may come from your organization's issuer or managed certificate pipeline. In your DNS zone, create a CNAME for each tenant's hostname pointing to the actual gateway frontend hostname from the infrastructure outputs.
3. Copy [values.yaml](chart/values.yaml). In the copy, replace the example hostnames and enter the two distinct Entra group object IDs. Keep certificate private keys in the Kubernetes Secrets, outside Helm values and Terraform state. Install the chart from this directory.

   ```sh
   helm upgrade --install tenant-ingress ./chart --namespace edge-system -f tenant-values.yaml \
     --set-string gatewayId="$GATEWAY_ID" --set-string wafId="$WAF_ID" --wait
   kubectl -n edge-system wait gateway/shared --for=condition=Programmed --timeout=10m
   kubectl get httproute,webapplicationfirewallpolicy -A -o yaml
   ```

Each HTTPRoute and its WAF policy must show accepted conditions and resolved references. Request both HTTPS hostnames and confirm each returns its own tenant label. Verify WAF inspection in the gateway logs. The workload NetworkPolicy permits TCP 8080 from the gateway association subnet. Check that direct access from the other tenant's pods is denied and that application readiness probes still pass. This example uses two copies of an unprivileged web server with distinct content. An operator workstation, private registry and secret-store integration can be supplied by the platform independently. [Azure WAF scope and verification](https://learn.microsoft.com/en-us/azure/web-application-firewall/ag/waf-application-gateway-for-containers-overview)

## Reproduce local checks

Run `terraform test` in the initialized Terraform root. For the cluster exercise, use Python with PyYAML, Bicep with snapshot support, Helm 3, OpenSSL, curl, kubectl, Docker and kind. The commands below create a disposable local cluster. The test requires fresh tenant and platform namespaces, and takes an explicit kind kubeconfig.

```sh
kind create cluster --name agc-tenants --image kindest/node:v1.37.0 --kubeconfig ./agc-kubeconfig
kubectl --kubeconfig ./agc-kubeconfig apply --server-side -f https://github.com/envoyproxy/gateway/releases/download/v1.10.1/install.yaml
kubectl --kubeconfig ./agc-kubeconfig -n envoy-gateway-system rollout status deployment/envoy-gateway --timeout=5m
python tests/check_gateway.py --kind-kubeconfig ./agc-kubeconfig
kind delete cluster --name agc-tenants
```

The suite compiles and evaluates Bicep, renders the pinned Microsoft controller chart and checks the rendered tenant chart. It substitutes Envoy Gateway's local class and frontend and allows the local gateway namespace in the workload NetworkPolicy. The controller and real TLS requests verify both tenant routes, rejection of an ungranted backend, rejection of attachment to another tenant's listener, separate certificates and ten RBAC decisions. Azure controller reconciliation, DNS, managed WAF enforcement, identity propagation and Azure CNI network policy enforcement require a deployed environment.

## Cost estimate

<!-- starter-cost:start -->
**Partial · Capacity + examples · eastus2**

| USD retail | Average day | Average month | Year |
|---|---:|---:|---:|
| Priced capacity | $15.58 | $473.77 | $5,685.24 |
| Including example usage | $16.37 | $497.79 | $5,973.48 |

The subtotal covers only the priced items. Unresolved costs are excluded.

[2026-12-13 · Cost details and missing inputs](examples/cost-estimate/README.md)
<!-- starter-cost:end -->
