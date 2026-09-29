# Architecture — Azure Container Registry Tasks
## Overview
ACR Tasks is a cloud-native CI pipeline for container images, running Dockerfile builds or multi-step YAML tasks on Azure-managed agents. Triggers include: git commits, base image updates, timer, and manual runs.

## Diagram
```
Timer (02:00 daily)
  └── ACR Task → Docker build → Push to ACR
                               └── Image: myapp:{{.Run.ID}}
```

## References
- [ACR Tasks overview](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-tasks-overview)
