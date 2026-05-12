\
  --workspace-name law-aks-prod
```

## Configuration Examples

### RBAC with Azure AD Groups

```bash
# Create Kubernetes role
kubectl apply -f - << 'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: developer
  namespace: default
rules:
- apiGroups: ["", "apps"]
  resources: ["pods", "services", "deployments"]
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
meta
  name: developer-binding
  namespace: default
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: developer
subjects:
- kind: Group
  name: <ad-group-id>
  apiGroup: rbac.authorization.k8s.io
EOF
```

### Pod Security Standard

```bash
# Apply restricted pod security standard
kubectl label namespace default pod-security.kubernetes.io/enforce=restricted \
  pod-security.kubernetes.io/audit=restricted \
  pod-security.kubernetes.io/warn=restricted
```

### Network Policy Example

```bash
# Allow specific pod-to-pod communication
kubectl apply -f - << 'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
meta
  name: allow-app-to-db
  namespace: default
spec:
  podSelector:
    matchLabels:
      app: database
  ingress:
  - from:
    - podSelector:
        matchLabels:
          app: web
    ports:
    - protocol: TCP
      port: 5432
EOF
```

### Workload Identity Example

```bash
# Create service account with workload identity
kubectl apply -f - << 'EOF'
apiVersion: v1
kind: ServiceAccount
meta
  name: workload-identity-sa
  namespace: default
  annotations:
    azure.workload.identity/client-id: <client-id>
---
apiVersion: v1
kind: Pod
meta
  name: app-pod
  namespace: default
  labels:
    azure.workload.identity/use: "true"
spec:
  serviceAccountName: workload-identity-sa
  containers:
  - name: app
    image: myapp:latest
    env:
    - name: AZURE_CLIENT_ID
      value: <client-id>
    - name: AZURE_TENANT_ID
      value: <tenant-id>
EOF
```
