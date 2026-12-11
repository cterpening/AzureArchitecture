# Retail sales in Fabric Warehouse

An immutable sales extract lands in a private ADLS Gen2 container. Fabric Warehouse reads the CSV through its workspace identity. The loader checks independent row and cent controls and calls a T-SQL stored procedure that publishes a product dimension, order-line facts and a batch receipt in one transaction. A view exposes sales totals by category through the warehouse SQL endpoint. [Microsoft architecture](https://learn.microsoft.com/azure/architecture/example-scenario/data/data-warehouse)

## Deploy and load

1. Use a workspace on a purchased Fabric F capacity, enable the workspace identity and record its service principal ID. In the existing `federated_product` Terraform object set `warehouse_ingest=true`, or set `warehouseIngest: true` in the `federatedProduct` Bicep object. Both native and AVM variants add the `warehouse-ingest` container to the governed ADLS account, grant the producer group Blob Data Contributor and the workspace identity Blob Data Reader on that container, and retain the workspace-specific storage firewall rule. The default keeps the existing resource set. Export `terraform output -json warehouse_contract` to `contract.json`, or save the **value** of the Bicep `warehouseContract` output as JSON. [Trusted workspace access](https://learn.microsoft.com/fabric/security/security-trusted-workspace-access)
2. From the permitted publisher subnet, use a member of the producer group to upload [sales-001.csv](sales-001.csv) to the root of `warehouse-ingest`. For example, use `az storage blob upload --auth-mode login --account-name <account> --container-name warehouse-ingest --name sales-001.csv --file sales-001.csv --overwrite false`. Issue each delivery a new filename and batch ID and obtain its controls from the source system. The sample contains four sales lines totaling 5,750 cents.
3. From this directory, install `python -m pip install -r requirements.txt` and sign Azure CLI into the Fabric tenant. The item creator needs workspace Contributor and permission to create a Warehouse item. The loading principal must be able to read workspace/item metadata, create and drop its input tables, write to the load tables, execute the reconciliation procedure and use the workspace identity for COPY. Initialization also installs the tables, procedure and view. Run under a dedicated ingest principal and reserve the `dbo.Retail*` objects for this workload. Consumer principals only need read access to the exposed data. [Warehouse item API](https://learn.microsoft.com/rest/api/fabric/warehouse/items/create-warehouse) · [Fabric ingestion permissions](https://learn.microsoft.com/fabric/data-warehouse/ingest-data)
4. Run the following command. The client checks the deployed workspace identity, pages through items, creates the Warehouse only when requested, waits for asynchronous provisioning, and reads the selected item's SQL endpoint from Fabric. The loader uses a distinct input table per invocation. Source reads use `COPY INTO` with workspace identity and the Azure SQL token secures the TDS connection. [Warehouse properties](https://learn.microsoft.com/rest/api/fabric/warehouse/items/get-warehouse) · [COPY syntax](https://learn.microsoft.com/sql/t-sql/statements/copy-into-transact-sql?view=fabric)

```sh
python load.py contract.json --database RetailDW --create-warehouse --initialize --batch daily001 --file sales-001.csv --rows 4 --cents 5750
```

Repeat the command without `--create-warehouse --initialize`. Expect Hardware to have 15 units and 350 cents and Tools to have three units and 5,400 cents. A reused batch ID must match all stored lines and controls. The procedure rejects duplicate line keys, a product changing categories, overlap with another batch, and batches with a wrong control total. Retry a Fabric write conflict with the same immutable file and batch ID. An interrupted client can leave a `dbo.RetailInput_<32 hex digits>` table. Confirm that invocation has stopped before removing its input table. [Fabric transaction behavior](https://learn.microsoft.com/fabric/data-warehouse/transactions)

For Power BI, create a semantic model on this Warehouse in Direct Lake mode. Add `RetailProduct` and `RetailSale`, use a one-to-many relationship on `sku` and create a gross-cents measure using `SUMX(RetailSale, RetailSale[units] * RetailSale[unit_cents])`. Reconcile a visual grouped by `RetailProduct[category]` against `dbo.RetailCategorySales`. Tenant permissions, capacity behavior, full Fabric COPY, Power BI model creation, Purview lineage and report rendering require live acceptance.

## Local checks

```powershell
$env:FIXTURE_SQL_PASSWORD = "T-" + [guid]::NewGuid().ToString("N") + "!a1"
docker compose -p retail-dw-proof up --build --abort-on-container-exit --exit-code-from verify
docker compose -p retail-dw-proof down -v
python -m unittest test_warehouse_item
python check_landing.py --bicep <bicep-executable>
```

[Babelfish over TDS](verify.py) runs the production dimension, fact, receipt and view SQL with a staged CSV. A local insert replaces Fabric's cloud-only COPY command. Two concurrent replays and five rejected batches leave the original state intact. A second successful batch brings the result to four products, five facts and 5,850 cents. The [item API tests](test_warehouse_item.py) use scripted responses for collision, identity, paging, long-running creation and endpoint checks.
