# Architecture — Azure Application Gateway v2

## Pattern
Layer-7 load balancer with integrated WAF for secure web application delivery.

## Topology

```
Internet ──▶ Public IP ──▶ App Gateway (WAF_v2)
                                 │ OWASP 3.2 Prevention
                                 ▼
                          Backend Pool (VMs/VMSS/App Service)
```

## Key Design Decisions

1. **WAF_v2** with OWASP 3.2 in Prevention mode
2. **Capacity = 2** fixed instances (use autoscale for production)
3. **Standard public IP** — zone-redundant in v2
4. **Port 80** listener — add HTTPS listener + cert for production

The optional inspected path places Azure Firewall Standard between the gateway subnet and a private web server. The gateway subnet routes the backend prefix to the firewall. The backend subnet routes replies to the gateway subnet through the same appliance. A network rule allows TCP 80 from the gateway to the server, and the backend NSG denies other inbound flows. [Packet path and acceptance checks](INSPECTED_BACKEND.md)
