# Azure Communication Services

Pattern #194 — Multi-channel communications (SMS, email, voice, chat) with Azure Communication Services.

## Overview

Azure Communication Services provides programmable communication capabilities that can be embedded in any application. This pattern deploys an ACS resource for SMS, email, and chat APIs.

## Resources Deployed

| Resource | Type | Purpose |
|---|---|---|
| Resource Group | Container | `Microsoft.Resources/resourceGroups` |
| ACS Instance | `Microsoft.Communication/communicationServices` | Comms platform |

## References

- [Azure Communication Services overview](https://learn.microsoft.com/en-us/azure/communication-services/overview)
