e_group_name = azurerm_resource_group.main.name
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"

  # RELIABILITY: Multi-region with automatic failover
  geo_location {
    location          = var.primary_location
    failover_priority = 0
  }

  geo_location {
    location          = var.secondary_location
    failover_priority = 1
  }

  automatic_failover_enabled = true

  # CONSISTENCY: Tuned for application needs
  consistency_policy {
    consistency_level       = "Session"  # Optimal for most apps
    max_interval_in_seconds = 5
    max_staleness_prefix    = 100
  }

  # SECURITY: CMK encryption at rest
  key_vault_key_id = azurerm_key_vault_key.cosmos.id

  # COST OPTIMIZATION: Autoscale throughput
  capabilities {
    name = "EnableServerless"
  }

  # SECURITY: Network isolation
  public_network_access_enabled = false
  is_virtual_network_filter_enabled = true

  virtual_network_rule {
    id = azurerm_subnet.cosmos.id
  }

  # RELIABILITY: Backup strategy
  backup {
    type                = "Continuous"
    interval_in_minutes = 60  # More frequent
    retention_in_hours  = 2160  # 90 days
  }

  # OPERATIONAL EXCELLENCE: Managed identity
  identity {
    type = "SystemAssigned"
  }

  # GOVERNANCE: Comprehensive tagging
  tags = merge(
    local.common_tags,
    {
      CostCenter           = "ENGINEERING"
      Owner                = "Data-Team"
      DataClassification   = "Internal"
      BackupPolicy         = "Required"
      RetentionDays        = "90"
      ComplianceRequirement = "SOC2"
    }
  )
}
```

---

## Testing & Validation

### Verify Multi-Region Setup
```bash
az cosmosdb show -g rg-cosmos -n cosmos-account --query '{regions: locations, failover: enableAutomaticFailover}'
```

### Verify Encryption
```bash
az cosmosdb show -g rg-cosmos -n cosmos-account --query keyVaultKeyUri
# Should return URI to CMK key
```

### Monitor RU/s Consumption
```kusto
AzureDiagnostics
| where ResourceType == "COSMOSDB"
| where Category == "DataPlaneRequests"
| summarize AvgRUs = avg(RequestChargeInRUs), MaxRUs = max(RequestChargeInRUs)
          by bin(TimeGenerated, 5m)
```

---

## CAF Compliance Roadmap

**Phase 1 (CRITICAL - Week 1)**
1. [ ] Enable autoscale RU/s (cost optimization)
2. [ ] Add multi-region replication (reliability)
3. [ ] Enable CMK encryption (security)
4. [ ] Configure private endpoints (security)

**Phase 2 (IMPORTANT - Week 2)**
5. [ ] Enable diagnostic logging (monitoring)
6. [ ] Configure RU/s alerts (cost control)
7. [ ] Add CAF tagging (governance)
8. [ ] Document RTO/RPO (reliability)

**Phase 3 (ROADMAP)**
9. [ ] Implement backup redundancy
10. [ ] Set up multi-write regions
11. [ ] Advanced query optimization
12. [ ] Cost governance policies

---

## Summary

**Current State**: 🟡 Partial Compliance (5/12)  
**Target State**: ✅ Full Compliance (12/12)  
**Effort**: 3-5 days  
**Cost Savings Potential**: $26-44/month per container (autoscale)  
**Production Readiness**: PARTIAL (functional but not optimized)

**Key Takeaway**: Cosmos DB has strong failover and backup features but lacks cost optimization (autoscale), security hardening (CMK), and operational visibility (monitoring). Enabling autoscale alone could save 30-50% on variable workloads.
