# Dual-stack peering and probe traffic

The hub and spoke each have one subnet containing an IPv4 and an IPv6 prefix. Azure installs routes for the remote VNet when both peerings are connected. The default deployment builds the network and its policies. Supplying an SSH public key adds a private VM in each subnet so operators can verify both directions and both address families. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/networking/guide/ipv6-architecture)

```mermaid
flowchart LR
    H["Hub subnet · IPv4 /24 and IPv6 /64"] <-->|"Two VNet peerings"| S["Spoke subnet · IPv4 /24 and IPv6 /64"]
    HV["Optional hub VM"] --- H
    S --- SV["Optional spoke VM"]
    HV --> HB["Hub boot diagnostics"]
    SV --> SB["Spoke boot diagnostics"]
```

The probe opens TCP port 22 on the peer's IPv4 address and IPv6 address independently. Subnet rules permit those connections from the opposite subnet and deny other inbound traffic. The probe reads the SSH identification prefix, closes the connection and writes the result to the VM console. No guest login or private SSH key is needed for the measurement. [Probe code](probe.py) · [Subnet and peering definitions](terraform/main.tf)

| Observation | What it establishes |
| --- | --- |
| Four successful messages across the two boot logs | Both guest interfaces, Azure routes, subnet rules and SSH listeners carried traffic at the time of the test. |
| IPv4 succeeds but IPv6 times out | Inspect the guest's secondary IPv6 configuration, the opposite subnet's IPv6 allow rule and effective routes for that prefix. |
| Neither VM was requested | The Terraform plans and Bicep snapshots can still validate resource wiring. End-to-end connectivity needs endpoints in the two subnets. |

The setup does not provide transit to another spoke, an on-premises gateway or a default internet route. The [starter guide](README.md) documents the address plan, controls, validation commands and cleanup.
