# Score SQL inventory on a Silk Echo clone

Use the private AKS cluster to run a small ONNX stockout classifier against a point-in-time SQL Server clone. Each request joins the clone's inventory with a versioned demand history. The Azure firewall routes TCP 1433 to the clone and denies it to the source. A separate observer verifies the SQL instance, database, tagged inference reads and file I/O at both hosts. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/ai-ml/architecture/ai-inferencing-on-azure-iaas) · [Silk Echo and Flex API](https://github.com/Kaminario/echo-public-docs)

## Prepare placement and permissions

Use a licensed Silk Cloud Data Platform deployment in Azure with a healthy DataPod, a supported SQL Server source on Silk volumes, a dedicated SQL clone host, and matching Flex agents registered at both hosts. Select a permitted synthetic or masked source and a fresh `pilot_` database name. Agree on zone, capacity, snapshot retention, masking and allowed clone age with the data owner. Supported host/OS/SQL versions, SQL application-consistent snapshot support and the Flex API version are controlled by the vendor release. A copy can contain the full source dataset.

Configure the [private AKS starter](../README.md) in the clone's region. Supply `silk_placement = { source_sql_ip = "10.91.2.4", clone_sql_ip = "10.91.3.4", zone = "2" }` to Terraform or the equivalent `silkPlacementConfig` Bicep object with fields `sourceSqlIp`, `cloneSqlIp` and `zone`. Substitute the actual private addresses. This profile creates a billed zonal CPU pool, pins the scoring pod to it, installs two explicit host routes and adds narrow firewall network rules. Review hub reachability to the data networks, return paths, NSGs, private DNS, same-zone placement and availability of Standard_D4s_v5. The clone listener must use the supplied address and port 1433. Ensure every alternate source SQL address/port is blocked independently. Control connectivity to the Flex management service belongs with the operator.

Use an existing operational view/table `dbo.Inventory(sku, quantity, watermark, committed_utc)` or adapt the fixed query and the matching model features for a masked pilot database. Use a UTC commit timestamp, a stable SKU key and a revision that changes on source updates. Verify the SQL host identities using `SELECT SERVERPROPERTY('ServerName'), DB_NAME()`. Keep the source DBA, Flex orchestration identity, observation identities and clone-only scoring login separate.

## Create a clone and stage the features

Edit [topology.example.json](topology.example.json) with the Flex host IDs, source database ID and the separately observed SQL identities. Install Python with the packages in [requirements.txt](requirements.txt). Set `SILK_FLEX_URL` to the trusted HTTPS Flex origin and inject `SILK_FLEX_TOKEN` through the operator secret store. For private PKI set `REQUESTS_CA_BUNDLE` to the approved CA bundle. Run in a protected work directory.

```powershell
python echo.py ./topology.json --journal ./clone.sqlite | Set-Content -Encoding utf8 ./receipt.json
```

The client inventories the registered databases, rejects existing destinations, calls Flex's validation endpoint, then requests one application-consistent snapshot and online clone. It polls the returned task and checks the source, destination, database IDs, snapshot timestamp and consistency against Flex's reported inventory. A durable request reference supports resuming the same journal after a timeout or an ambiguous submission. Inspect the reference in Flex if the task cannot be identified. Start a new journal and unused destination name for a new generation. Use the vendor's reviewed retention process for old snapshots and clones.

On the **destination SQL instance only**, provision a dedicated login, map it into the new clone as `pilot_reader`, and grant `SELECT` on `dbo.Inventory`. Match its server certificate to the private DNS name used by the pod and use the approved CA. At runtime the app checks its actual host and database, rejects a login with write access to the table and refuses expired snapshot receipts. It records the row revision and age separately from the snapshot's age.

Export a permitted versioned history window into `history.json`. The included [sample](history.example.json) supports the two synthetic SKUs. For a Fabric lakehouse, use a private operator with OneLake read access, sign into its tenant, then fetch the feature object by workspace and lakehouse IDs. The signed-in operator needs permission to read the file. [OneLake access APIs](https://learn.microsoft.com/en-us/fabric/onelake/onelake-access-api)

```powershell
python export_history.py --workspace $workspaceId --lakehouse $lakehouseId --file forecast/daily-demand.json --output ./history.json
```

## Serve and verify predictions

Build [Dockerfile](Dockerfile), push the image to your approved registry and reference the resulting digest in [workload.yaml](workload.yaml). The build fits a logistic classifier on labeled synthetic stock/demand examples and exports it to ONNX. Before production use, train and validate an appropriate model on representative, permitted history. The included CPU model requires neither Azure ML training nor a GPU allocation.

Create a dedicated Kubernetes namespace and a `silk-inference-config` ConfigMap with `receipt.json`, `history.json` and the public `sql-ca.pem` bundle. Supply the externally managed `clone-reader` Secret with `CLONE_SQL_DNS`, `CLONE_READER` and `CLONE_PASSWORD`. Access to the operational source and the Flex token is unnecessary for the pod. Apply the manifest from a private AKS client and wait for the deployment. The service is cluster-internal. A scoped operator can port-forward or use the existing internal authenticated application. Test a real prediction after rollout.

```powershell
kubectl -n $ns create configmap silk-inference-config --from-file=receipt.json --from-file=history.json --from-file=sql-ca.pem
kubectl -n $ns apply -f ./workload.yaml
kubectl -n $ns rollout status deployment/silk-inference
kubectl -n $ns port-forward svc/silk-inference 8080:8080
```

Run the benchmark from a separate authorized operator network. Provide `SOURCE_SQL_DNS`, `SOURCE_DB`, `SOURCE_OBSERVER`, `SOURCE_OBSERVER_PASSWORD`, `SOURCE_CA` and the corresponding `CLONE_` variables. The observation login needs read access to SQL query and I/O statistics, including VIEW SERVER PERFORMANCE STATE for SQL Server 2022. Keep these credentials off application workers. Use an isolated measurement interval and the expected clone receipt.

```powershell
python benchmark.py http://127.0.0.1:8080/predict ./receipt.json --sku A100 --requests 40
```

The report contains HTTP median/p95 latency, maximum snapshot age, row watermarks, tagged scoring query/reads and database file reads/bytes at both servers. Tagged queries must appear on the clone and stay at zero on the source. File I/O includes other traffic and cache effects. SQL plan eviction, a restart or concurrent use of the same scoring query can invalidate a comparison. Retain a matched idle interval and repeat under representative concurrency when measuring production impact. Refresh the clone and verify a newer source watermark before accepting the freshness objective. Record live results against the agreed SLA.

## Reproduce the local drill

Install Python, the test dependencies and a Docker engine for Linux containers. Run `python tests/drill.py` from this directory. The drill generates a private test CA, starts two TLS SQL Server 2022 Developer instances, exercises the production Flex HTTP client against a simulated endpoint, and takes a real checksummed copy-only backup of the source. It restores the data into the separate SQL instance, changes the source after capture, runs the actual ONNX predictor over HTTP through a SELECT-only login, and reads SQL's query and I/O counters on both sides. It rejects stale receipts, the source endpoint and an overprivileged clone credential. The backup/restore fixture supplies the clone locally. Licensed Silk thin cloning, physical I/O offload, Azure zone placement, OneLake access and operational performance require a live pilot. The parent [Terraform tests](../terraform/tests/egress.tftest.hcl) and [Bicep snapshots](../tests/check_egress.py) cover both existing profiles and the optional Silk configuration.

To exercise the Kubernetes service too, build the Dockerfile and set `SILK_INFERENCE_IMAGE` to its local tag and `SILK_KIND` to the kind binary before running the drill. The test loads the image into a disposable cluster, applies the scoring Deployment and Service, supplies the clone CA and read-only SQL login, and sends a prediction through a port-forward. The cluster is removed during cleanup.
