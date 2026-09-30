# Architecture Notes — Zero Trust Network Access

## Zero Trust Principles Applied

### 1. Verify Explicitly
- **Firewall Premium**: Every network flow is inspected (IDPS signatures + TLS inspection)
- **Key Vault Audit Logs**: Every secret access is logged — who accessed what, when, from where
- **NSG Flow Logs**: All accepted/denied connections are recorded to Log Analytics

### 2. Least-Privilege Access
- **NSG DenyAllInbound**: Default deny posture — only explicitly allowed traffic passes
- **Key Vault RBAC**: Each identity gets only the specific Key Vault role it needs (Secrets User, not Contributor)
- **User-Assigned MSI**: Workloads authenticate with identity, not with credentials

### 3. Assume Breach
- **Azure Firewall IDPS**: Detects and blocks known attack patterns even for allowed traffic
- **TLS Inspection**: Firewall decrypts, inspects, re-encrypts HTTPS traffic to detect C2 callbacks
- **90-day Log Retention**: Enables forensic investigation after a security incident
- **Log Analytics**: Centralized telemetry for SIEM integration (Microsoft Sentinel)

## Firewall Policy (Premium)
| Feature | Standard | Premium |
|---------|---------|---------|
| IDPS | ❌ | ✅ 60k+ signatures |
| TLS Inspection | ❌ | ✅ |
| URL Filtering | ❌ | ✅ with categories |
| Web Categories | ❌ | ✅ |
| Threat Intelligence | ✅ | ✅ |

Premium Firewall Policy selected for IDPS and TLS inspection, which are Zero Trust requirements.

## NSG Rule Philosophy
- Default: `DenyAllInbound` at priority 4096 (last rule)
- Allowlist: explicit rules for each permitted flow (not "allow-all from trusted subnet")
- This implements micro-segmentation even within the VNet

## Key Vault Zero Trust Configuration
| Setting | Value | Why |
|---------|-------|-----|
| `public_network_access_enabled` | `false` | No internet access — Private Endpoint required |
| `purge_protection_enabled` | `true` | Prevents deleted secrets from being purged for 90 days |
| `soft_delete_retention_days` | `90` | 90-day recovery window |
| `enableRbacAuthorization` | `true` | RBAC over legacy Access Policies |

## Known Gaps (sandbox vs production)

1. No Private Endpoint for Key Vault — production requires `azurerm_private_endpoint` in `snet-private-endpoints`
2. No IDPS policy rules — production must configure IDPS mode (`Alert` or `Deny`) on the Firewall Policy rule collection
3. No TLS inspection certificate — production requires an intermediate CA cert in Key Vault for TLS inspection
4. No User-Defined Routes — UDR needed to force all traffic through the firewall (0.0.0.0/0 → Firewall private IP)
5. No Microsoft Sentinel workspace — production should connect Log Analytics to Sentinel for SIEM/SOAR

## References

- [Azure Zero Trust security](https://learn.microsoft.com/en-us/security/zero-trust/azure-infrastructure-overview)
- [Azure Firewall Premium features](https://learn.microsoft.com/en-us/azure/firewall/premium-features)
- [Zero Trust network for web apps](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/gateway/application-gateway-before-azure-firewall)
- [CAF Security baseline](https://learn.microsoft.com/en-us/azure/cloud-adoption-framework/secure/)
