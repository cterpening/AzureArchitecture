# Architecture — Azure Monitor SIEM (Microsoft Sentinel)

## Overview

Microsoft Sentinel is Azure's cloud-native SIEM + SOAR. It ingests security signals from Azure, Microsoft 365, on-premises, and third-party sources into a Log Analytics workspace, runs analytics rules to detect threats, and triggers automated playbooks (Logic Apps) for response.

## Architecture Diagram

```
Data Sources → Log Analytics workspace (Sentinel enabled)
  ├── Azure AD → Identity analytics
  ├── Azure Activity → Control plane audit
  ├── Office 365 → Collaboration threat detection
  └── Custom CEF/Syslog → On-premises/third-party

Log Analytics → Sentinel Analytics Rules → Incidents
                              └── Automation Rules → Playbooks (Logic Apps)
```

## References
- [Microsoft Sentinel overview](https://learn.microsoft.com/en-us/azure/sentinel/overview)
