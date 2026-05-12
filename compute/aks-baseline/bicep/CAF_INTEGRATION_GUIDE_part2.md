## Cost Analysis

### Per Month Estimate (3 system nodes + 3 user nodes, Standard_D4s_v3)

**AKS Cluster Management**
- Control plane: Free with Azure-managed offering
- **Total Cluster**: $0/month

**Virtual Machines (6x Standard_D4s_v3)**
- Per VM: ~$150/month
- 6 VMs: ~$900/month
- **Total VMs**: $900/month

**Load Balancers**
- Standard LB: ~$20/month
- Ingress LB: ~$20/month
- **Total LB**: $40/month

**Storage**
- Managed disks (OS + data): ~$100/month
- ACR (Premium): ~$200/month
- **Total Storage**: $300/month

**Networking**
- VNet: ~$1/month
- NSGs: ~$2/month
- Data transfer: ~$50/month
- **Total Networking**: $53/month

**Monitoring**
- Container Insights: ~$30-50/month
- Log Analytics: ~$50-100/month
- **Total Monitoring**: $80-150/month

**Monthly Total**: ~$1,373-1,443/month

### Cost Optimization Tips

1. **Node Pool Optimization**
   - Use spot instances for non-critical workloads (-70%)
   - Right-size VMs based on actual usage
   - Schedule node scale-down during off-hours

2. **Container Registry**
   - Use Standard tier instead of Premium if possible
   - Enable image garbage collection
   - Archive old images

3. **Storage Optimization**
   - Use Standard disks for non-critical data
   - Implement PVC cleanup policies
   - Archive logs to cool storage

## CAF Compliance Checklist

- [x] **Security**
  - Network policies (Calico) for pod segmentation
  - Pod Security Standards (restricted)
  - Azure AD integration with RBAC
  - Managed identities for workload authentication
  - Network policies for egress control
  - Secrets CSI driver for secure secret management
  - Image scanning and vulnerability assessment
  - Soft delete for ACR
  - Audit logging enabled

- [x] **Reliability**
  - 3 control plane replicas (HA)
  - Multi-node deployment (3+ user nodes)
  - Cluster autoscaling enabled
  - Multiple availability zones (AZ-aware)
  - Storage snapshots for disaster recovery
  - Backup/restore capabilities
  - Health probes and self-healing

- [x] **Operational Excellence**
  - IaC (Bicep) for reproducible deployments
  - Container Insights monitoring
  - Log Analytics for centralized logging
  - Audit logging for compliance
  - Kubernetes RBAC and Azure AD integration
  - GitOps-ready architecture
  - Helm for package management

- [x] **Cost Optimization**
  - Right-sized VM selection
  - Cluster autoscaling for efficiency
  - Resource requests/limits configured
  - Spot instances for fault-tolerant workloads
  - Reserved instances for baseline capacity
  - Resource tagging for cost tracking

- [x] **Performance Efficiency**
  - Azure CNI for advanced networking
  - Premium managed disks for I/O-intensive workloads
  - Horizontal Pod Autoscaler (HPA) enabled
  - Vertical Pod Autoscaler (VPA) optional
  - Service-to-service communication optimization
  - Network policies for traffic optimization

## Post-Deployment

### Verification

```bash
# Check cluster health
kubectl cluster-info
kubectl get nodes
kubectl get componentstatuses

# Verify network policies
kubectl get networkpolicies --all-namespaces

# Check pod security standards
kubectl get ns default -o yaml | grep pod-security

# Verify monitoring
kubectl get ds -n kube-system | grep omsagent

# Check container registry access
kubectl get events | grep acr
```

### Health Checks

```bash
# View cluster metrics
az aks show --resource-group rg-aks-prod-eastus --name aks-prod-eastus

# Check node status
kubectl describe node <node-name>

# View pod status
kubectl get pods --all-namespaces

# Check ingress
kubectl get ingress --all-namespaces

# Monitor resource usage
kubectl top nodes
kubectl top pods --all-namespaces
```

## Troubleshooting

### Issue: Pods Not Starting

```bash
# Check pod events
kubectl describe pod <pod-name> -n <namespace>

# View pod logs
kubectl logs <pod-name> -n <namespace>

# Check resource constraints
kubectl get resourcequotas -n <namespace>

# Verify network policies
kubectl get networkpolicies -n <namespace>
```

### Issue: Network Connectivity Problems

```bash
# Test pod-to-pod communication
kubectl exec -it <pod-name> -n <namespace> -- ping <target-pod-ip>

# Check DNS resolution
kubectl exec -it <pod-name> -n <namespace> -- nslookup kubernetes.default

# Verify network policies
kubectl describe networkpolicy <policy-name> -n <namespace>

# Check ingress status
kubectl describe ingress <ingress-name> -n <namespace>
```

### Issue: Image Pull Failures

```bash
# Verify ACR connectivity
az acr login --name <acr-name>

# Check managed identity permissions
az role assignment list \
  --assignee <principal-id> \
  --scope /subscriptions/<sub-id>/resourceGroups/rg-aks-prod-eastus

# View image pull errors
kubectl describe pod <pod-name> -n <namespace> | grep -A 10 Events
```

### Issue: High CPU/Memory Usage

```bash
# Identify resource hogs
kubectl top pods --all-namespaces --sort-by=memory
kubectl top pods --all-namespaces --sort-by=cpu

# Check resource limits
kubectl describe node <node-name>

# Scale up if needed
az aks nodepool scale \
  --resource-group rg-aks-prod-eastus \
  --cluster-name aks-prod-eastus \
  --name nodepool1 \
  --node-count 5
```

## Security Best Practices

1. **Cluster Access**
   - Use Azure AD for authentication
   - Enable RBAC authorization
   - Use service accounts for workloads
   - Rotate credentials regularly

2. **Network Security**
   - Implement network policies
   - Use private endpoints where possible
   - Restrict API server access
   - Enable egress control

3. **Container Security**
   - Scan images for vulnerabilities
   - Use signed images
   - Implement admission controllers
   - Enforce pod security standards

4. **Data Protection**
   - Encrypt secrets with CSI driver
   - Use managed identities
   - Enable audit logging
   - Implement backup/restore

## Performance Optimization

1. **Pod Performance**
   - Set appropriate resource requests/limits
   - Use horizontal pod autoscaling
   - Implement health checks
   - Enable readiness probes

2. **Node Performance**
   - Choose appropriate VM sizes
   - Use spot instances for non-critical workloads
   - Implement cluster autoscaling
   - Monitor node resource usage

3. **Network Performance**
   - Use Azure CNI for better performance
   - Implement service mesh for traffic management
   - Enable connection pooling
   - Optimize ingress routing

## Day 2 Operations

### Cluster Upgrades

```bash
# Check available versions
az aks get-upgrades \
  --resource-group rg-aks-prod-eastus \
  --name aks-prod-eastus

# Upgrade cluster
az aks upgrade \
  --resource-group rg-aks-prod-eastus \
  --name aks-prod-eastus \
  --kubernetes-version 1.29

# Upgrade node pools
az aks nodepool upgrade \
  --resource-group rg-aks-prod-eastus \
  --cluster-name aks-prod-eastus \
  --name nodepool1 \
  --kubernetes-version 1.29
```

### Backup and Recovery

```bash
# Backup cluster state
kubectl get all --all-namespaces -o yaml > cluster-backup.yaml

# Backup PVCs
kubectl get pvc --all-namespaces -o yaml > pvc-backup.yaml

# Restore from backup
kubectl apply -f cluster-backup.yaml
```

## References

- [AKS Best Practices](https://docs.microsoft.com/en-us/azure/aks/best-practices)
- [Network Policies with Calico](https://docs.microsoft.com/en-us/azure/aks/use-network-policies)
- [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)
- [Azure AD Integration](https://docs.microsoft.com/en-us/azure/aks/managed-aad)
- [Key Vault CSI Driver](https://docs.microsoft.com/en-us/azure/aks/csi-secrets-store-driver)
- [CAF Best Practices](https://docs.microsoft.com/en-us/azure/cloud-adoption-framework/)
