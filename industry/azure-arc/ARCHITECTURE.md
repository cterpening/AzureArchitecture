# Azure Arc Hybrid Management — Architecture

## Overview

Azure Arc extends the Azure control plane to resources running outside of Azure — on-premises data centers, edge locations, and other cloud providers. This reference architecture covers the Azure management-plane infrastructure required to govern, monitor, and operate hybrid fleets at scale.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│  On-Premises / Edge                                                          │
│                                                                              │
│  ┌─────────────────────┐    ┌──────────────────────────┐                   │
│  │  Physical / VM      │    │  Kubernetes Cluster       │                   │
│  │  Servers            │    │  (any distribution)       │                   │
│  │  ┌───────────────┐  │    │  ┌────────────────────┐  │                   │
│  │  │ Arc CM Agent  │  │    │  │ Arc K8s Agent      │  │                   │
│  │  └───────┬───────┘  │    │  └─────────┬──────────┘  │                   │
│  └──────────┼──────────┘    └────────────┼──────────────┘                   │
│             │  HTTPS 443                 │  HTTPS 443                        │
└─────────────┼─────────────────────────── ┼────────────────────────────────────┘
              │                            │
              ▼                            ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│  Azure (Management Plane)                                                    │
│                                                                              │
│  Resource Group: rg-<project>-<env>                                         │
│  ┌────────────────────────────────────────────────────────────────────────┐ │
│  │  Governance                                                             │ │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │ │
│  │  │  Azure Policy Initiative: Configure Azure Arc-enabled machines   │  │ │
│  │  │  Custom Policy: Require monitoring agent                         │  │ │
│  │  └──────────────────────────────────────────────────────────────────┘  │ │
│  │                                                                         │ │
│  │  Identity & Secrets                                                     │ │
│  │  ┌─────────────────────┐  ┌────────────────────────────────────────┐   │ │
│  │  │ User-Assigned UAMI  │  │  Key Vault (RBAC)                      │   │ │
│  │  │ Arc Onboarding Role │  │  Agent credentials, extension secrets  │   │ │
│  │  └─────────────────────┘  └────────────────────────────────────────┘   │ │
│  │                                                                         │ │
│  │  Observability                                                          │ │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │ │
│  │  │  Log Analytics Workspace                                         │  │ │
│  │  │    ├── VM Insights (performance + dependency maps)               │  │ │
│  │  │    ├── Change Tracking (inventory, config changes)               │  │ │
│  │  │    └── Update Management (patch status, schedules)               │  │ │
│  │  └──────────────────────────────────────────────────────────────────┘  │ │
│  │                                                                         │ │
│  │  Automation                                                             │ │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │ │
│  │  │  Azure Automation Account                                        │  │ │
│  │  │    ├── Update schedules (patch waves)                            │  │ │
│  │  │    └── Runbooks (onboarding, remediation)                        │  │ │
│  │  └──────────────────────────────────────────────────────────────────┘  │ │
│  │                                                                         │ │
│  │  Arc-enabled Servers                    Arc-enabled Kubernetes          │ │
│  │  ┌────────────────────────────┐  ┌──────────────────────────────────┐  │ │
│  │  │  HybridCompute/machines    │  │  Kubernetes/connectedClusters    │  │ │
│  │  │    ├── MMA extension       │  │    ├── Container Insights ext.   │  │ │
│  │  │    └── Dependency Agent    │  │    └── Flux v2 (GitOps)          │  │ │
│  │  └────────────────────────────┘  └──────────────────────────────────┘  │ │
│  └────────────────────────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Key Design Decisions

### Arc Agent Communication

The Connected Machine agent establishes an outbound HTTPS connection to Azure endpoints on port 443. No inbound ports are required on the on-premises firewall. The agent authenticates using:

1. **Service principal** (for automated at-scale onboarding)
2. **Managed identity** (for Azure-hosted machines)
3. **Interactive browser** (for single-machine manual onboarding)

Required Azure endpoints for Arc connectivity are documented at [aka.ms/AzureArcNetworkRequirements](https://aka.ms/AzureArcNetworkRequirements).

### Identity Model

```
Onboarding identity:  User-Assigned Managed Identity
  Role assignments:
    - Azure Connected Machine Onboarding  (scope: resource group)
    - Log Analytics Contributor           (scope: Log Analytics workspace)
    - Key Vault Secrets User              (scope: Key Vault)

Arc server system identity (post-onboarding):
  Assigned automatically by Azure
  Used for: extension installation, policy remediation

Policy assignment identity: System-Assigned (per assignment)
  Role assignments:
    - Contributor (scope: resource group) — for DeployIfNotExists remediation
```

### Monitoring Architecture

All telemetry flows from on-premises machines to the central Log Analytics workspace:

```
Arc Server → MMA Agent → Log Analytics → VM Insights / Alerts / Workbooks
                       → Change Tracking (inventory, changes)
                       → Update Management (missing patches)

Arc K8s   → Container Insights → Log Analytics → Container metrics / logs
          → Flux v2             → Git repo sync → Kubernetes manifests applied
```

**Key metrics collected by VM Insights:**
- CPU, memory, disk I/O, network throughput
- Process inventory and dependency maps
- Guest OS performance counters

**Key data collected by Change Tracking:**
- Software inventory (installed applications)
- File integrity monitoring (configurable paths)
- Registry monitoring (Windows)
- Services and daemons

### Update Management

Azure Automation Update Management provides:

1. **Assessment**: Scans Arc servers and reports missing patches
2. **Scheduling**: Creates maintenance windows aligned to patch waves
3. **Orchestration**: Triggers patching via MMA → Windows Update / yum / apt
4. **Reporting**: Compliance dashboards in Log Analytics

Recommended patch wave schedule:

| Wave | Scope | Schedule |
|---|---|---|
| Wave 1 | Dev/non-prod Linux | Week 1, Tuesday 02:00 |
| Wave 2 | Dev/non-prod Windows | Week 1, Wednesday 02:00 |
| Wave 3 | Prod Linux | Week 2, Tuesday 02:00 |
| Wave 4 | Prod Windows | Week 2, Wednesday 02:00 |

### GitOps Architecture (Flux v2)

Flux v2 is deployed as a Kubernetes extension on Arc-enabled clusters. It reconciles cluster state from a Git repository on a configurable interval.

```
Git Repository (source of truth)
  └── clusters/
        ├── base/         ← namespace, RBAC, network policies
        └── apps/         ← application workloads
              ├── app1/
              └── app2/

Flux Controller (running in arc cluster)
  ├── GitRepository source  — polls Git every 60s
  ├── Kustomization          — applies manifests, prunes deleted resources
  └── Reconciliation loop   — drift detection + remediation
```

**Benefits:**
- Declarative, auditable application delivery
- Automatic rollback on Git revert
- No direct cluster access needed for deployments
- Works through firewall (outbound HTTPS only)

### Policy Governance

The built-in "Configure Azure Arc-enabled machines" initiative includes policies that:

| Policy | Effect |
|---|---|
| Deploy MMA to Linux Arc machines | DeployIfNotExists |
| Deploy MMA to Windows Arc machines | DeployIfNotExists |
| Deploy Dependency Agent to Linux Arc machines | DeployIfNotExists |
| Deploy Dependency Agent to Windows Arc machines | DeployIfNotExists |
| Configure Log Analytics for Change Tracking | DeployIfNotExists |
| Enable Microsoft Defender for Servers | AuditIfNotExists |

The custom policy (`require-mma-arc-*`) audits any Arc server missing the monitoring agent, generating a compliance finding in Azure Policy.

## Security Considerations

### Network Security

- Arc agent uses outbound port 443 only; no inbound rules required
- Key Vault network ACLs should be restricted to known IP ranges in production
- Arc Kubernetes agent does not require inbound access to the cluster
- GitOps pulls from Git (outbound HTTPS); no webhook push required

### Credential Management

- No long-lived service principal secrets stored in code or Terraform state
- Managed identity used for Azure-side operations
- Key Vault access uses RBAC (not legacy access policies)
- Arc server system-assigned identities are scoped to the machine only

### Defender for Cloud Integration

When `enable_defender = true`, Microsoft Defender for Servers Plan 2 is enabled:

- Vulnerability assessment (Qualys or Defender DSAT)
- Adaptive application controls
- File integrity monitoring
- Just-in-time VM access (for Arc servers with compatible OS)
- EDR integration (Microsoft Defender for Endpoint)

## Scalability

### At-Scale Onboarding

For onboarding large fleets (100+ servers), use the service principal method:

```bash
# Create a service principal with Arc Onboarding role
az ad sp create-for-rbac \
  --name sp-arc-onboarding \
  --role "Azure Connected Machine Onboarding" \
  --scopes /subscriptions/<sub>/resourceGroups/<rg>

# Use the service principal credentials in the onboarding script
# Scripts available at: portal.azure.com → Azure Arc → Servers → Add
```

For Windows domain environments, use Group Policy to deploy the agent MSI and run `azcmagent connect` with service principal credentials.

### Multi-Region

Deploy one Log Analytics workspace per region to minimize cross-region data egress costs. Use Azure Monitor cross-workspace queries or a centralized workspace approach depending on compliance requirements.

### Multi-Subscription

Use Azure Lighthouse or Azure Arc to manage resources across subscriptions from a single management tenant. Assign the Arc Onboarding role at the management group scope for subscription-spanning onboarding.

## Operational Runbooks

### Verify Arc Connectivity

```bash
# List all Arc-enabled servers in the resource group
az connectedmachine list \
  --resource-group rg-<project>-<env> \
  --output table

# Check Arc agent status on a Linux machine
sudo azcmagent show

# Check Arc agent status on Windows (PowerShell)
& "$env:ProgramFiles\AzureConnectedMachineAgent\azcmagent.exe" show
```

### Force Policy Remediation

```bash
# Trigger a remediation task for a non-compliant assignment
az policy remediation create \
  --name remediate-mma \
  --policy-assignment arc-governance-<project>-<env> \
  --resource-group rg-<project>-<env>
```

### View Update Compliance

```bash
# Query missing patches via Log Analytics
az monitor log-analytics query \
  --workspace <workspace-id> \
  --analytics-query "Update | where UpdateState == 'Needed' | summarize count() by Computer, Classification" \
  --output table
```

## Reference Links

- [Azure Arc overview](https://learn.microsoft.com/en-us/azure/azure-arc/overview)
- [Arc-enabled servers documentation](https://learn.microsoft.com/en-us/azure/azure-arc/servers/)
- [Arc-enabled Kubernetes documentation](https://learn.microsoft.com/en-us/azure/azure-arc/kubernetes/)
- [Flux v2 GitOps with Arc](https://learn.microsoft.com/en-us/azure/azure-arc/kubernetes/tutorial-use-gitops-flux2)
- [Azure Policy for Arc](https://learn.microsoft.com/en-us/azure/azure-arc/servers/security-controls-policy)
- [Update Management with Arc](https://learn.microsoft.com/en-us/azure/automation/update-management/overview)
- [CAF Hybrid and multicloud](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/scenarios/hybrid/)
