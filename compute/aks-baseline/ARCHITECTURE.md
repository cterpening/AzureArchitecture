# AKS Baseline Architecture - Detailed Design

## Overview
This document provides detailed architectural design notes for the Azure Kubernetes Service (AKS) baseline implementation. It covers design decisions, component interactions, network topology, security controls, and operational patterns.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                          Azure Subscription                          │
│                                                                       │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                      Resource Group                          │   │
│  │                                                               │   │
│  │  ┌──────────────────────────────────────────────────────┐   │   │
│  │  │              Virtual Network (10.0.0.0/16)           │   │   │
│  │  │                                                       │   │   │
│  │  │  ┌─────────────────────────────────────────────┐    │   │   │
│  │  │  │  AKS System Subnet (10.0.0.0/22)            │    │   │   │
│  │  │  │  ┌────────┐ ┌────────┐ ┌────────┐          │    │   │   │
│  │  │  │  │ Node 1 │ │ Node 2 │ │ Node 3 │          │    │   │   │
│  │  │  │  │  AZ-1  │ │  AZ-2  │ │  AZ-3  │          │    │   │   │
│  │  │  │  └────────┘ └────────┘ └────────┘          │    │   │   │
│  │  │  └─────────────────────────────────────────────┘    │   │   │
│  │  │                                                       │   │   │
│  │  │  ┌─────────────────────────────────────────────┐    │   │   │
│  │  │  │  AKS User Subnet (10.0.4.0/22)              │    │   │   │
│  │  │  │  ┌────────┐ ┌────────┐ ┌────────┐          │    │   │   │
│  │  │  │  │ Node 4 │ │ Node 5 │ │ Node 6 │          │    │   │   │
│  │  │  │  │  AZ-1  │ │  AZ-2  │ │  AZ-3  │          │    │   │   │
│  │  │  │  └────────┘ └────────┘ └────────┘          │    │   │   │
│  │  │  └─────────────────────────────────────────────┘    │   │   │
│  │  │                                                       │   │   │
│  │  │  ┌─────────────────────────────────────────────┐    │   │   │
│  │  │  │  Pod Subnet (10.0.8.0/20)                   │    │   │   │
│  │  │  │  (Dynamic pod IP allocation)                │    │   │   │
│  │  │  └─────────────────────────────────────────────┘    │   │   │
│  │  └──────────────────────────────────────────────────────┘   │   │
│  │                                                               │   │
│  │  ┌──────────────────┐  ┌──────────────────┐                │   │
│  │  │  Azure Container │  │  Log Analytics   │                │   │
│  │  │     Registry     │  │    Workspace     │                │   │
│  │  └──────────────────┘  └──────────────────┘                │   │
│  │                                                               │   │
│  │  ┌──────────────────────────────────────────────────────┐   │   │
│  │  │           AKS Cluster (Managed Control Plane)        │   │   │
│  │  │  ┌────────────┐  ┌────────────┐  ┌────────────┐     │   │   │
│  │  │  │ API Server │  │  Scheduler │  │ Controller │     │   │   │
│  │  │  │            │  │            │  │  Manager   │     │   │   │
│  │  │  └────────────┘  └────────────┘  └────────────┘     │   │   │
│  │  └──────────────────────────────────────────────────────┘   │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                                                                       │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐    │
│  │  Azure Monitor  │  │  Azure Policy   │  │  Azure Key      │    │
│  │  (Insights)     │  │  (Governance)   │  │  Vault          │    │
│  └─────────────────┘  └─────────────────┘  └─────────────────┘    │
└─────────────────────────────────────────────────────────────────────┘
```

## Design Decisions

### 1. Network Architecture

#### Azure CNI vs Kubenet
**Decision**: Use Azure CNI (Container Network Interface)

**Rationale**:
- Pods receive IP addresses from the VNet address space
- Direct connectivity between pods and VNet resources
- Better integration with Azure networking features
- Support for network policies (Azure or Calico)
- Required for Windows node pools (if needed in future)

**Trade-offs**:
- Higher IP address consumption (requires larger subnets)
- Slightly more complex network planning
- Better performance and security vs Kubenet

#### Subnet Design
**Decision**: Separate subnets for system nodes, user nodes, and pods

**Subnet Allocation**:
- System Node Subnet: /22 (1024 IPs) - Conservative for system workloads
- User Node Subnet: /22 (1024 IPs) - Allows for significant scaling
- Pod Subnet: /20 (4096 IPs) - Supports large number of pods

**Rationale**:
- Isolation between system and user workloads
- Flexibility for different NSG rules per subnet
- Easier troubleshooting and network monitoring
- Supports future growth without re-architecture

### 2. Node Pool Strategy

#### System vs User Node Pools
**Decision**: Separate system and user node pools

**System Node Pool**:
- Purpose: Run critical system pods (CoreDNS, metrics-server, etc.)
- Size: 3 nodes minimum (high availability)
- VM Size: Standard_D4s_v3 (4 vCPU, 16 GB RAM)
- Taints: CriticalAddonsOnly=true:NoSchedule
- No autoscaling (stable system workload)

**User Node Pool**:
- Purpose: Run application workloads
- Size: 3-10 nodes (autoscaling enabled)
- VM Size: Configurable based on workload requirements
- No taints (accepts all workloads)
- Autoscaling enabled for cost optimization

**Rationale**:
- Prevents application workloads from impacting system stability
- Allows independent scaling of system and user workloads
- Better resource allocation and cost management
- Follows AKS best practices

### 3. Availability and Resilience

#### Availability Zones
**Decision**: Deploy nodes across 3 availability zones

**Implementation**:
- System nodes: 1 node per zone (3 total)
- User nodes: Distributed across zones
- Load balancer: Zone-redundant

**Rationale**:
- Protection against datacenter-level failures
- 99.95% SLA for multi-zone clusters (vs 99.9% single zone)
- No additional cost for zone distribution
- Required for production workloads

#### Cluster Autoscaler
**Decision**: Enable cluster autoscaler on user node pool

**Configuration**:
- Min nodes: 3 (one per zone)
- Max nodes: 10 (configurable)
- Scale-down delay: 10 minutes
- Scale-down unneeded time: 10 minutes

**Rationale**:
- Automatic capacity management
- Cost optimization during low-traffic periods
- Maintains minimum availability requirements
- Responds to workload demands

### 4. Security Architecture

#### Identity and Access Management
**Decision**: Azure AD integration with RBAC

**Components**:
- Azure AD authentication for cluster access
- Kubernetes RBAC for authorization
- Managed identity for cluster operations
- Pod identity for application-level access

**Rationale**:
- Centralized identity management
- No credential management overhead
- Fine-grained access control
- Audit trail for all operations

#### Network Security
**Decision**: Network policies with Azure CNI

**Implementation**:
- Azure Network Policy or Calico
- Default deny ingress/egress policies
- Explicit allow rules for required traffic
- NSGs on subnets for additional layer

**Rationale**:
- Defense in depth approach
- Microsegmentation within cluster
- Compliance with security standards
- Protection against lateral movement

#### Private Cluster Option
**Decision**: Configurable (default: public with authorized IPs)

**Public Cluster**:
- API server accessible from internet
- Authorized IP ranges restrict access
- Easier for development and CI/CD
- Lower operational complexity

**Private Cluster**:
- API server only accessible from VNet
- Requires VPN or ExpressRoute for access
- Higher security for sensitive workloads
- More complex operational model

**Rationale**:
- Flexibility based on security requirements
- Public cluster suitable for most scenarios
- Private cluster available for high-security needs

### 5. Monitoring and Observability

#### Container Insights
**Decision**: Enable Azure Monitor Container Insights

**Capabilities**:
- Real-time performance monitoring
- Log aggregation and analysis
- Metrics collection (CPU, memory, disk, network)
- Alerting on cluster and pod health
- Integration with Azure Monitor

**Rationale**:
- Native Azure integration
- Comprehensive visibility
- No additional agent management
- Cost-effective for Azure workloads

#### Log Analytics
**Decision**: Dedicated Log Analytics workspace

**Configuration**:
- 30-day retention (configurable)
- Diagnostic settings enabled
- Custom queries and dashboards
- Integration with Azure Sentinel (optional)

**Rationale**:
- Centralized log management
- Advanced query capabilities (KQL)
- Long-term log retention
- Compliance and audit requirements

### 6. Container Registry

#### Azure Container Registry Integration
**Decision**: Private ACR with managed identity authentication

**Configuration**:
- ACR SKU: Standard or Premium
- Private endpoint (optional)
- Geo-replication (Premium SKU)
- Managed identity for pull access

**Rationale**:
- Secure image storage
- No credential management
- Low latency image pulls
- Compliance with security policies

## Component Interactions

### Pod Lifecycle
1. Developer pushes image to ACR
2. Deployment manifest applied to cluster
3. Scheduler assigns pod to node
4. Kubelet pulls image from ACR (using managed identity)
5. Container runtime starts pod
6. Pod receives IP from pod subnet
7. Network policies applied
8. Service exposes pod (if applicable)
9. Ingress routes external traffic (if applicable)

### Scaling Flow
1. HPA monitors pod metrics
2. HPA scales deployment replicas
3. Pending pods trigger cluster autoscaler
4. Cluster autoscaler provisions new nodes
5. Nodes join cluster and become ready
6. Scheduler assigns pending pods to new nodes
7. Pods start and become ready

### Monitoring Flow
1. Container Insights agent collects metrics
2. Metrics sent to Log Analytics workspace
3. Azure Monitor processes and stores data
4. Dashboards display real-time metrics
5. Alerts trigger on threshold violations
6. Notifications sent to configured channels

## Network Traffic Flows

### Ingress Traffic
```
Internet → Load Balancer → Service (LoadBalancer) → Pod
Internet → Application Gateway → Ingress Controller → Service → Pod
```

### Egress Traffic
```
Pod → Service CIDR → CoreDNS → External DNS
Pod → NAT Gateway/Load Balancer → Internet
Pod → Private Endpoint → Azure Service
```

### Internal Traffic
```
Pod → Service CIDR → Service → Pod (same/different node)
Pod → Pod (direct, same subnet)
Node → API Server (control plane communication)
```

## Security Controls

### Network Layer
- NSGs on subnets (stateful firewall)
- Network policies (pod-to-pod traffic)
- Private endpoints for Azure services
- Azure Firewall for egress filtering (optional)

### Identity Layer
- Azure AD authentication
- Kubernetes RBAC authorization
- Managed identities (no credentials)
- Pod identity for workload access

### Application Layer
- Image scanning in ACR
- Pod security policies/standards
- Azure Policy for Kubernetes
- Secrets in Azure Key Vault

### Data Layer
- Encryption at rest (Azure disk encryption)
- Encryption in transit (TLS)
- Key management with Key Vault
- Backup and disaster recovery

## Operational Patterns

### Deployment Strategy
- Blue-green deployments
- Canary releases
- Rolling updates (default)
- Rollback capabilities

### Scaling Strategy
- Horizontal pod autoscaling (HPA)
- Vertical pod autoscaling (VPA)
- Cluster autoscaling
- Manual scaling for predictable loads

### Upgrade Strategy
- Maintenance windows
- Node surge during upgrades
- Pod disruption budgets
- Automated node image updates

### Backup Strategy
- Velero for cluster backups
- Azure Backup for persistent volumes
- Configuration as code (GitOps)
- Disaster recovery procedures

## Performance Considerations

### Node Sizing
- Right-size based on workload requirements
- Consider memory-to-CPU ratio
- Account for system overhead (kubelet, OS)
- Use Premium SSD for OS disks

### Network Performance
- Azure CNI provides better performance than Kubenet
- Use accelerated networking on VMs
- Consider proximity placement groups for latency-sensitive workloads
- Monitor network throttling

### Storage Performance
- Use Premium SSD for production workloads
- Consider Azure NetApp Files for high-performance NFS
- Use ephemeral OS disks for stateless workloads
- Implement storage classes for different tiers

## Cost Optimization

### Compute
- Use cluster autoscaler to scale down
- Consider spot instances for fault-tolerant workloads
- Right-size node VMs
- Use reserved instances for predictable workloads

### Storage
- Use appropriate storage tiers
- Implement lifecycle policies
- Clean up unused persistent volumes
- Use ephemeral storage where possible

### Networking
- Minimize cross-region traffic
- Use Azure CDN for static content
- Optimize egress traffic
- Consider private endpoints vs public

### Monitoring
- Optimize Log Analytics data ingestion
- Use sampling for high-volume logs
- Implement retention policies
- Archive old logs to cheaper storage

## Future Enhancements

### Short Term
- Add Application Gateway Ingress Controller
- Implement Azure Key Vault CSI driver
- Add pod identity examples
- Configure Azure Policy definitions

### Medium Term
- Implement GitOps with Flux
- Add service mesh (Istio/Linkerd)
- Multi-region deployment
- Advanced monitoring with Prometheus/Grafana

### Long Term
- Zero-trust networking
- Advanced security scanning
- ML-based anomaly detection
- Chaos engineering integration

## References
- [AKS Best Practices](https://learn.microsoft.com/en-us/azure/aks/best-practices)
- [Azure CNI Networking](https://learn.microsoft.com/en-us/azure/aks/configure-azure-cni)
- [AKS Security Best Practices](https://learn.microsoft.com/en-us/azure/aks/security-best-practices)
- [AKS Baseline Architecture](https://learn.microsoft.com/en-us/azure/architecture/reference-architectures/containers/aks/baseline-aks)