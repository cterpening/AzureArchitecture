# AKS Baseline - Example Kubernetes Manifests

This directory contains example Kubernetes manifests for deploying a sample application to the AKS baseline cluster.

## Files

- `namespace.yaml` - Creates a dedicated namespace for the sample application
- `deployment.yaml` - Deploys a sample NGINX application with 3 replicas
- `service.yaml` - Exposes the application via a LoadBalancer service
- `ingress.yaml` - (Optional) Ingress configuration for NGINX Ingress Controller

## Prerequisites

- AKS cluster deployed and running
- kubectl configured to access the cluster
- (Optional) NGINX Ingress Controller installed for ingress example

## Deployment Steps

### 1. Verify Cluster Access

```bash
kubectl get nodes
kubectl get namespaces
```

### 2. Deploy the Sample Application

Apply the manifests in order:

```bash
# Create namespace
kubectl apply -f namespace.yaml

# Deploy application
kubectl apply -f deployment.yaml

# Create service
kubectl apply -f service.yaml

# (Optional) Create ingress
kubectl apply -f ingress.yaml
```

Or apply all at once:

```bash
kubectl apply -f .
```

### 3. Verify Deployment

```bash
# Check namespace
kubectl get namespace sample-app

# Check deployment
kubectl get deployment -n sample-app
kubectl get pods -n sample-app

# Check service
kubectl get service -n sample-app

# Get external IP (may take a few minutes)
kubectl get service sample-app -n sample-app --watch
```

### 4. Access the Application

Once the LoadBalancer service has an external IP:

```bash
# Get the external IP
EXTERNAL_IP=$(kubectl get service sample-app -n sample-app -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Access the application
curl http://$EXTERNAL_IP
```

## Manifest Details

### Namespace

Creates a dedicated namespace `sample-app` for isolation.

### Deployment

- **Replicas**: 3 for high availability
- **Image**: nginx:1.25-alpine (lightweight NGINX)
- **Node Selector**: Targets user node pool (system pool has taints)
- **Resources**: 
  - Requests: 100m CPU, 128Mi memory
  - Limits: 250m CPU, 256Mi memory
- **Health Checks**: Liveness and readiness probes configured
- **Anti-Affinity**: Spreads pods across different nodes

### Service

- **Type**: LoadBalancer (creates Azure Load Balancer)
- **Port**: 80 (HTTP)
- **Selector**: Routes traffic to pods with label `app: sample-app`

### Ingress (Optional)

- **Ingress Class**: nginx (requires NGINX Ingress Controller)
- **Host**: sample-app.example.com (update with your domain)
- **Path**: / (root path)

## Installing NGINX Ingress Controller

If you want to use the ingress example, install NGINX Ingress Controller:

```bash
# Add Helm repository
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update

# Install NGINX Ingress Controller
helm install nginx-ingress ingress-nginx/ingress-nginx \
  --namespace ingress-nginx \
  --create-namespace \
  --set controller.service.annotations."service\.beta\.kubernetes\.io/azure-load-balancer-health-probe-request-path"=/healthz
```

Wait for the ingress controller to be ready:

```bash
kubectl get service -n ingress-nginx --watch
```

Update the ingress.yaml with your domain and apply it.

## Scaling the Application

### Manual Scaling

```bash
# Scale to 5 replicas
kubectl scale deployment sample-app -n sample-app --replicas=5

# Verify
kubectl get pods -n sample-app
```

### Horizontal Pod Autoscaler

Create an HPA to automatically scale based on CPU:

```bash
kubectl autoscale deployment sample-app \
  -n sample-app \
  --cpu-percent=70 \
  --min=3 \
  --max=10

# Check HPA status
kubectl get hpa -n sample-app
```

## Monitoring

### View Logs

```bash
# View logs from all pods
kubectl logs -n sample-app -l app=sample-app

# Follow logs
kubectl logs -n sample-app -l app=sample-app -f

# View logs from specific pod
kubectl logs -n sample-app <pod-name>
```

### View Pod Details

```bash
# Describe deployment
kubectl describe deployment sample-app -n sample-app

# Describe pods
kubectl describe pods -n sample-app

# Get pod events
kubectl get events -n sample-app --sort-by='.lastTimestamp'
```

### Execute Commands in Pod

```bash
# Get shell access
kubectl exec -it -n sample-app <pod-name> -- /bin/sh

# Run a command
kubectl exec -n sample-app <pod-name> -- nginx -v
```

## Testing High Availability

### Test Pod Failure

Delete a pod and watch it be recreated:

```bash
# Delete a pod
kubectl delete pod -n sample-app <pod-name>

# Watch pods
kubectl get pods -n sample-app --watch
```

### Test Node Failure

Drain a node and watch pods reschedule:

```bash
# Get nodes
kubectl get nodes

# Drain a node (replace with actual node name)
kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data

# Watch pods reschedule
kubectl get pods -n sample-app -o wide --watch

# Uncordon the node when done
kubectl uncordon <node-name>
```

## Load Testing

Generate load to test autoscaling:

```bash
# Run a load generator pod
kubectl run -it --rm load-generator \
  --image=busybox \
  --restart=Never \
  -- /bin/sh -c "while sleep 0.01; do wget -q -O- http://sample-app.sample-app; done"

# In another terminal, watch HPA
kubectl get hpa -n sample-app --watch

# Watch pods scale
kubectl get pods -n sample-app --watch
```

## Cleanup

Remove the sample application:

```bash
# Delete all resources
kubectl delete -f .

# Or delete namespace (removes everything in it)
kubectl delete namespace sample-app
```

## Customization

### Using Your Own Container Image

1. Build and push your image to ACR:
   ```bash
   # Login to ACR
   az acr login --name <acr-name>
   
   # Build and push
   docker build -t <acr-name>.azurecr.io/myapp:v1 .
   docker push <acr-name>.azurecr.io/myapp:v1
   ```

2. Update `deployment.yaml`:
   ```yaml
   containers:
   - name: myapp
     image: <acr-name>.azurecr.io/myapp:v1
   ```

### Adding Environment Variables

Update `deployment.yaml`:

```yaml
containers:
- name: nginx
  image: nginx:1.25-alpine
  env:
  - name: MY_VAR
    value: "my-value"
  - name: SECRET_VAR
    valueFrom:
      secretKeyRef:
        name: my-secret
        key: password
```

### Using ConfigMaps

Create a ConfigMap:

```bash
kubectl create configmap app-config \
  -n sample-app \
  --from-literal=key1=value1 \
  --from-literal=key2=value2
```

Mount in deployment:

```yaml
containers:
- name: nginx
  image: nginx:1.25-alpine
  envFrom:
  - configMapRef:
      name: app-config
```

### Using Secrets

Create a secret:

```bash
kubectl create secret generic app-secret \
  -n sample-app \
  --from-literal=password=mysecretpassword
```

Use in deployment:

```yaml
containers:
- name: nginx
  image: nginx:1.25-alpine
  env:
  - name: PASSWORD
    valueFrom:
      secretKeyRef:
        name: app-secret
        key: password
```

## Best Practices Demonstrated

1. **Resource Requests and Limits**: Ensures proper scheduling and prevents resource exhaustion
2. **Health Checks**: Liveness and readiness probes for automatic recovery
3. **Pod Anti-Affinity**: Spreads pods across nodes for high availability
4. **Node Selectors**: Targets appropriate node pools
5. **Multiple Replicas**: Ensures availability during updates and failures
6. **Namespace Isolation**: Separates applications logically

## Additional Resources

- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [AKS Best Practices](https://learn.microsoft.com/en-us/azure/aks/best-practices)
- [kubectl Cheat Sheet](https://kubernetes.io/docs/reference/kubectl/cheatsheet/)