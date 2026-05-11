   enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: true  // Was: false → NOW: true
    
    // CRITICAL FIX #2: Add network ACLs
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
      virtualNetworkRules: [
        {
          id: '${networkSecurityModule.outputs.appSubnetId}'
        }
      ]
      ipRules: []
    }
    
    // CRITICAL FIX #3: Use RBAC (not access policies)
    enableRbacAuthorization: true
    accessPolicies: []  // Empty - use RBAC instead
    
    enabledForDeployment: false
    enabledForDiskEncryption: false
    enabledForTemplateDeployment: false
  }
}

// CRITICAL FIX #4: Add diagnostics
resource kvDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${keyVaultName}-diagnostics'
  scope: keyVault
  properties: {
    workspaceId: logAnalytics.id
    logs: [
      {
        category: 'AuditEvent'
        enabled: true
        retentionPolicy: { enabled: true, days: 365 }
      }
    ]
  }
}

// CRITICAL FIX #5: Use RBAC for App Service
resource kvRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: keyVault
  name: guid(keyVault.id, appService.identity.principalId, 'SecretsUser')
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')
    principalId: appService.identity.principalId
    principalType: 'ServicePrincipal'
  }
}
```

---

## Deployment Instructions

### Deploy CAF-Compliant Key Vault

```bash
# Deploy standalone KV module
az deployment group create \
  --resource-group rg-keyvault-prod \
  --template-file keyvault-security-module/bicep/main.bicep \
  --parameters \
    keyVaultName="kv-app-prod-eastus" \
    environment="prod" \
    skuTier="premium" \
    enableNetworkRestriction=true \
    enablePurgeProtection=true \
    allowedSubnetIds="['/subscriptions/.../subnets/app-subnet']" \
    logAnalyticsWorkspaceId="/subscriptions/.../workspaces/law-prod"
```

### Verify Compliance

```bash
# Check purge protection
az keyvault show -n kv-app-prod-eastus --query properties.enablePurgeProtection
# Output: true

# Check network ACLs
az keyvault show -n kv-app-prod-eastus --query properties.networkAcls
# Output: {defaultAction: "Deny", bypass: "AzureServices", ...}

# Check RBAC is enabled
az keyvault show -n kv-app-prod-eastus --query properties.enableRbacAuthorization
# Output: true

# Check diagnostics
az monitor diagnostic-settings list -n kv-app-prod-eastus
# Output: [...diagnostics configured...]
```

---

## Monitoring Audit Logs

### Query: Who accessed what secret when?

```kusto
AzureDiagnostics
| where ResourceType == "VAULTS"
| where OperationName in ("SecretGet", "SecretList", "SecretSet", "SecretDelete")
| project 
    TimeGenerated,
    OperationName,
    ResourceName = tostring(parse_json(resource_1s).name),
    Identity = identity_claim_oid_s,
    ClientIP = client_s,
    CorrelationId = correlation_id_s
| sort by TimeGenerated desc
| take 100
```

### Query: Failed access attempts (security incident detection)

```kusto
AzureDiagnostics
| where ResourceType == "VAULTS"
| where ResultSignature != "OK"
| where TimeGenerated > ago(24h)
| summarize FailureCount = count(), UniqueClientIPs = dcount(client_s)
          by ResourceName, ResultSignature
| sort by FailureCount desc
```

---

## Compliance Testing

### Test 1: Purge Protection
```bash
# Try to purge key vault (should fail)
az keyvault delete --name kv-test -g rg-test
# Error: Cannot purge purge-protected vault
```

### Test 2: Network Isolation
```bash
# From internet (should fail)
curl -H "Authorization: Bearer $TOKEN" \
  https://kv-app-prod-eastus.vault.azure.net/secrets/
# Error: 403 Forbidden - network policy denied

# From app subnet (should succeed)
# Requires authentication, but network ACL allows it
```

### Test 3: RBAC (Least Privilege)
```bash
# App service with SecretsUser role should only see assigned secret
# Other secrets should be inaccessible
az keyvault secret list --vault-name kv-app-prod-eastus
# Error: Insufficient permissions
```

---

## Migration from v1.0 → v2.0

### Step 1: Backup current secrets
```bash
KV_NAME="kv-basicweb-prod"
for secret in $(az keyvault secret list --vault-name $KV_NAME --query '[].name' -o tsv); do
  az keyvault secret show --vault-name $KV_NAME --name $secret > ${secret}.json
done
```

### Step 2: Deploy new KV with purge protection
```bash
az deployment group create \
  --resource-group rg-prod \
  --template-file keyvault-security-module/bicep/main.bicep \
  --parameters keyVaultName="kv-app-prod-v2" \
               enablePurgeProtection=true
```

### Step 3: Restore secrets
```bash
for secret_file in *.json; do
  secret_name="${secret_file%.json}"
  value=$(jq -r '.value' $secret_file)
  az keyvault secret set --vault-name kv-app-prod-v2 --name $secret_name --value "$value"
done
```

### Step 4: Update applications
```bash
# Update app settings to point to new KV
az webapp config appsettings set \
  --name app-prod \
  --resource-group rg-prod \
  --settings KeyVaultUri="https://kv-app-prod-v2.vault.azure.net/"
```

### Step 5: Decommission old KV (after 90 days)
```bash
# After soft-delete window, can permanently delete
az keyvault purge --name kv-basicweb-prod --location eastus
```

---

## Summary

**Status**: 🟡 → ✅ (4/10 → 10/10 compliance)  
**Effort**: 1 day implementation + testing  
**Risk Reduction**: CRITICAL → LOW  
**Cost Impact**: Minimal (premium SKU +$0.35/day for prod)

**Next Steps**:
1. Deploy CAF-compliant Key Vault module
2. Update all reference architectures
3. Enable audit logging and monitoring
4. Document secret rotation procedures
5. Set up compliance scanning
