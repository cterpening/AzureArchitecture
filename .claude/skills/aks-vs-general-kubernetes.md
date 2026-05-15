# AKS Vs General Kubernetes

- Use general Kubernetes guidance for manifests, probes, resources, namespaces, RBAC, and Helm hygiene.
- Use AKS-specific guidance for workload identity, Azure networking, Azure ingress integrations, and cluster deployment checks.
- If the cluster platform is unknown, ask before assuming AKS-specific commands or Azure resource names.
- Keep commands portable unless the user has confirmed AKS, Azure CLI context, and the intended subscription.
