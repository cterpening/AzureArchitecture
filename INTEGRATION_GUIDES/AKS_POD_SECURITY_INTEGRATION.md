# AKS + Pod Security Standards Integration Guide

## Overview
Enable Pod Security Standards (PSS), network policies, and RBAC hardening in AKS.

## Integration Points

### 1. Pod Security Standards
```hcl
resource "azurerm_kubernetes_cluster" "main" {
  # ... existing config ...

  workload_identity_enabled = true
  
  # Enable Pod Security Policy (deprecated) OR Pod Security Standards (new)
  # For Kubernetes 1.25+, use Pod Security Standards
  
  http_application_routing_enabled = false
}

# Apply Pod Security Standards via namespace label
resource "kubernetes_namespace" "restricted" {
  metadata {
    name = "apps"
    labels = {
      "pod-security.kubernetes.io/enforce" = "restricted"
      "pod-security.kubernetes.io/audit"   = "restricted"
      "pod-security.kubernetes.io/warn"    = "restricted"
    }
  }
}
```

### 2. Network Policies
```hcl
# Azure Network Policy (Calico)
resource "azurerm_kubernetes_cluster" "main" {
  # ... existing config ...
  
  network_profile {
    network_policy = "azure"  # or "calico"
    network_plugin = "azure"
  }
}

# Kubernetes Network Policy
resource "kubernetes_network_policy" "app_isolation" {
  metadata {
    name      = "app-isolation"
    namespace = kubernetes_namespace.restricted.metadata[0].name
  }

  spec {
    pod_selector {
      match_labels = {
        role = "app"
      }
    }

    policy_types = ["Ingress", "Egress"]

    ingress {
      from {
        namespace_selector {
          match_labels = {
            name = kubernetes_namespace.restricted.metadata[0].name
          }
        }
      }
      ports {
        protocol = "TCP"
        port     = "8080"
      }
    }

    egress {
      to {
        namespace_selector {}
      }
      ports {
        protocol = "TCP"
        port     = "443"
      }
    }
  }
}
```

### 3. RBAC & Workload Identity
```hcl
# Workload Identity for pod authentication
resource "azurerm_user_assigned_identity" "app_identity" {
  name                = "${local.resource_prefix}-app-identity"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
}

# Federated credential for Kubernetes service account
resource "azurerm_federated_identity_credential" "app" {
  name                = "app-fic"
  resource_group_name = azurerm_resource_group.main.name
  audience            = ["api://AzureADTokenExchange"]
  issuer              = azurerm_kubernetes_cluster.main.oidc_issuer_url
  parent_id           = azurerm_user_assigned_identity.app_identity.id
  subject             = "system:serviceaccount:apps:app-sa"
}

# Kubernetes Service Account
resource "kubernetes_service_account" "app" {
  metadata {
    name      = "app-sa"
    namespace = kubernetes_namespace.restricted.metadata[0].name
    annotations = {
      "azure.workload.identity/client-id" = azurerm_user_assigned_identity.app_identity.client_id
    }
  }
}
```

### 4. Container Security Context
```yaml
apiVersion: v1
kind: Pod
meta
  name: secure-app
spec:
  serviceAccountName: app-sa
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
    fsGroup: 2000
    seccompProfile:
      type: RuntimeDefault
  containers:
  - name: app
    image: myapp:latest
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
      capabilities:
        drop:
        - ALL
    resources:
      requests:
        memory: "128Mi"
        cpu: "100m"
      limits:
        memory: "256Mi"
        cpu: "500m"
```

## Deployment Steps

1. Enable network policy in AKS cluster
2. Apply Pod Security Standards labels to namespaces
3. Create network policies for pod-to-pod communication
4. Setup workload identity for Azure resource access
5. Apply security contexts to pods
6. Monitor PSS violations in audit logs

## Testing

```bash
# Check Pod Security Standards status
kubectl label namespace apps --overwrite \
  pod-security.kubernetes.io/enforce=restricted

# Test network policy (should fail)
kubectl run -it test --image=nginx -n apps
kubectl run -it debug --image=alpine -n apps -- ping test
# Should be blocked by network policy

# Verify workload identity
kubectl get pods -n apps -o json | jq '.items[].metadata.annotations'
```

## Cost Impact
- Network Policy: Included in AKS
- Workload Identity: Included
- Pod Security Standards: Included
- **Total**: $0 additional

## Next Steps
1. Enable network policies
2. Apply PSS labels to production namespaces
3. Test pod isolation
4. Configure audit logging for PSS violations