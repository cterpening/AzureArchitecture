# Architecture Notes: Azure Service Fabric Stateful Microservices

## Reliable Services State Model

Service Fabric Reliable Services use `IReliableDictionary` and `IReliableQueue` backed by a distributed log (Reliable State Manager). State is replicated synchronously to a quorum of replicas — no separate Redis or SQL needed for service state.

```csharp
var myDict = await StateManager.GetOrAddAsync<IReliableDictionary<string, int>>("counter");
using var tx = StateManager.CreateTransaction();
await myDict.AddOrUpdateAsync(tx, "key", 1, (k, v) => v + 1);
await tx.CommitAsync();
```

## Reliable Actors

The Actor model virtualises stateful entities. Each actor has a unique ID, runs on a single thread (no concurrency within actor), and state is persisted automatically.

```csharp
[StatePersistence(StatePersistence.Persisted)]
class CounterActor : Actor, ICounterActor
{
    public async Task<int> IncrementAsync()
    {
        var count = await StateManager.GetOrAddAsync<int>("count", 0);
        await StateManager.SetStateAsync("count", count + 1);
        return count + 1;
    }
}
```

## Node Type Design

```
Primary Node Type (required):
  - Hosts system services (Failover Manager, Naming Service, Image Store)
  - Min 5 nodes for Silver reliability
  - SKU: Standard_D2s_v3 or larger

Secondary Node Types (optional):
  - Dedicated to specific workload types
  - Can be scaled independently
  - Can use different VM SKUs (GPU, high-memory)
```

## Certificate Management

SF requires node-to-node and client-to-cluster TLS. This pattern uses Key Vault with:
- Self-signed certificate for dev/test
- Auto-renewal 30 days before expiry

For production, use a CA-signed cert via Key Vault DigiCert or Let's Encrypt integration.

**Thumbprint-based vs common name**: Thumbprint binding requires cert rotation to update cluster. Use **common name + issuer thumbprint** for zero-downtime cert rotation:

```hcl
certificate_common_names {
  common_names {
    certificate_common_name       = "CN=myapp-sf"
    certificate_issuer_thumbprint = ""
  }
  x509_store_name = "My"
}
```

## VMSS Integration

The Terraform cluster resource only provisions the SF management layer. The actual node VMs are provisioned as VMSS with the `ServiceFabricNode` extension pointing to the cluster:

```hcl
extension {
  name                       = "ServiceFabricNodeVmExt"
  publisher                  = "Microsoft.Azure.ServiceFabric"
  type                       = "ServiceFabricNode"
  type_handler_version       = "1.1"
  settings = jsonencode({
    clusterEndpoint    = azurerm_service_fabric_cluster.main.cluster_endpoint
    nodeTypeRef        = "primary"
    dataPath           = "D:\\\\SvcFab"
    durabilityLevel    = "Silver"
    certificate = {
      thumbprint      = azurerm_key_vault_certificate.cluster.thumbprint
      x509StoreName   = "My"
    }
  })
}
```

## References

- [SF cluster creation with ARM](https://learn.microsoft.com/en-us/azure/service-fabric/service-fabric-cluster-creation-via-arm)
- [Reliable State Manager](https://learn.microsoft.com/en-us/azure/service-fabric/service-fabric-reliable-services-reliable-collections)
- [Reliable Actors](https://learn.microsoft.com/en-us/azure/service-fabric/service-fabric-reliable-actors-introduction)
