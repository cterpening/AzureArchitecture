# CAF assessment for the Azure Arc data controller

| Area | Current evidence | Installation verification |
| --- | --- | --- |
| Governance and identity | Six CAF tags on starter-owned resources. The extension's existing system-assigned identity drives Arc. The cluster operator retains ownership of the resource group. | Confirm extension identity, resource-group access, budget owner and tenant policy. |
| Security | Direct connectivity, live custom-location namespace lookup and release-aligned image inputs. The monitoring template resolves workspace credentials at deployment. | Review egress, registry access, Kubernetes RBAC, state backend access and workspace key rotation. |
| Operations | Both templates configure optional direct-mode log and metric upload. The repository tracks a reviewed exception for ARM diagnostic settings on the data controller. | Confirm the Kubernetes custom resource is Ready and actual log and metric ingestion succeeds. |
| Reliability | The released Kubernetes profile supplies persistent storage, service exposure and resource sizing. | Confirm storage classes, capacity, backups and recovery procedures for the actual data services. |
| Cost | Workspace creation and retention are configurable. Node, disk, load balancer and ingestion costs depend on the installation. | Establish production budget, retention and cost alerts for the target subscription. |

Local tests check both infrastructure entry points and installation inputs. Production readiness and workload recovery require validation on the target cluster. [Starter operations](../ARCHITECTURE.md)

## Revision history

| Rev | Date | Author | Score (sandbox / prod) | Changes |
|---|---|---|---|---|
| A | 2026-10-02 | IBM Bob | ~35% / ~68% | Initial full 5-pillar assessment. Broken diagnostic target and ARM placeholder values identified as critical gaps. |
| B | 2026-12-09 | Repository maintainers | Not rescored | Updated stable direct-mode deployment, cluster profile and monitoring integration. Documented remaining installation checks and service retirements. |
