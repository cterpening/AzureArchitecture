# Architecture Decision Record — Azure Virtual Desktop Enterprise

## Status
Implemented

## Context

Remote work and hybrid work scenarios require a secure, managed virtual desktop solution. Azure Virtual Desktop (AVD) provides cloud-hosted Windows desktops and apps with centralised management, Entra ID authentication, and FSLogix profile containers for persistent user state.

## Key Design Decisions

### AD-001: Pooled Host Pool with BreadthFirst Load Balancing

**Decision**: Pooled type with BreadthFirst distributes new sessions across all available session hosts.

**Rationale**: BreadthFirst minimises the number of sessions per VM, improving responsiveness. DepthFirst fills one VM before moving to the next — appropriate for cost optimisation in environments with predictable usage patterns.

### AD-002: Windows 11 25H2 AVD Multi-Session Image

**Decision**: Use `MicrosoftWindowsDesktop/windows-11/win11-25h2-avd` as the base image.

**Rationale**: The AVD-optimised image includes FSLogix agent, Teams media optimisation, and performance tuning for multi-session scenarios. Windows 11 Enterprise multi-session 25H2 receives updates through October 10, 2028. [Windows servicing calendar](https://learn.microsoft.com/en-us/windows/release-health/supported-versions-windows-client)

### AD-003: FSLogix on Azure Files with AAD Kerberos

**Decision**: Profile containers stored on Azure Files with AAD Kerberos authentication.

**Rationale**: Eliminates Active Directory dependency for profile storage. Users' FSLogix containers roam automatically when connecting to any session host in the pool.

### AD-004: NSG Blocks Direct RDP

**Decision**: NSG allows RDP only from `WindowsVirtualDesktop` service tag; deny rule for direct internet RDP.

**Rationale**: All AVD connections flow through the Azure Virtual Desktop gateway (HTTPS/443). Direct RDP from the internet would bypass the control plane and MFA enforcement.

### AD-005: User-Assigned Managed Identity

**Decision**: Session host VMs use a user-assigned managed identity.

**Rationale**: Enables passwordless access to Azure Files (SMB) and Key Vault from session hosts without hardcoded credentials.

## Security Considerations

- All user connections authenticated via Entra ID + MFA
- RDP traffic encrypted in transit via AVD RDP Shortpath or HTTPS tunnel
- Session hosts on private subnet — no public IP
- NSG blocks direct RDP
- FSLogix containers encrypted at rest (Azure Storage SSE)
- Key Vault purge protection + RBAC auth

## References

- [AVD enterprise architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/wvd/windows-virtual-desktop)
- [FSLogix with Azure Files](https://learn.microsoft.com/en-us/azure/virtual-desktop/fslogix-containers-azure-files)
- [AVD security guide](https://learn.microsoft.com/en-us/azure/virtual-desktop/security-guide)

---
*Made with IBM Bob — Azure Architecture Accelerator*
