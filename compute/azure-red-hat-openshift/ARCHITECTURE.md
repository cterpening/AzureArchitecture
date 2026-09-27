# Architecture Decision Record — Azure Red Hat OpenShift

## Status
Implemented

## Key Decisions

### AD-001: Public API + Ingress
Default deployment uses public visibility. Switch both `api_server_profile.visibility` and `ingress_profile.visibility` to `Private` for enterprise deployments.

### AD-002: Master Nodes Standard_D8s_v3
ARO requires minimum 3 master nodes. D8s_v3 is the minimum recommended size.

### AD-003: Pull Secret Required
ARO requires a Red Hat pull secret for access to container images. Obtain from cloud.redhat.com. Pass as a sensitive variable.

## References
- [ARO getting started](https://learn.microsoft.com/en-us/azure/openshift/tutorial-create-cluster)

---
*Made with IBM Bob — Azure Architecture Accelerator*
