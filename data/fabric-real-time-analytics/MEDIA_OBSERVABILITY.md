# Media playback observability with Fabric

This companion implements the Event Hubs route in Microsoft's [media monitoring architecture](https://learn.microsoft.com/azure/architecture/example-scenario/monitoring/monitoring-observable-systems-media). A player emits one summary per playback attempt. A trusted producer batches summaries into Event Hubs. A Fabric eventstream routes them into Eventhouse, a table update policy validates them, and a Real-Time Dashboard shows playback quality and the latest alert state for each regional CDN.

## Collect a session

Attach the observer before calling play on an HTML audio or video element. Use an opaque, unique playback-attempt ID plus coarse region, device class, content ID and CDN name. The callback receives a JSON object ready for a trusted application collector. Keep the same session ID when retrying delivery.

```javascript
import {observePlayback} from "./media/player.mjs";

const detach = observePlayback(video, {
  sessionId: crypto.randomUUID(), region: "east", device: "web",
  cdn: "cdn-a", contentId: "sample-film"
}, record => queueForDelivery(record));
```

The observer uses the first playing event for startup, counts waiting after playback as rebuffering, and excludes pauses from the play and stall durations. It emits on ended or player error and removes its listeners. Call `detach()` when abandoning an attempt. The starter includes a trusted JSONL producer and synthetic browser events. A production player needs its own authenticated collection endpoint, delivery queue and consent/retention settings.

## Reproduce the measurements locally

From the starter directory, install Node.js 22+ and Python 3.12+, create a virtual environment and install `media/requirements.txt`. Run `node media/trace.mjs` to print seven deterministic playback summaries. The tests exercise the observer and Azure Event Hubs SDK's actual AMQP batch encoding.

For the full query test, start a disposable Microsoft Kusto emulator on a loopback port using the [Microsoft installation instructions and license terms](https://learn.microsoft.com/azure/data-explorer/kusto-emulator-install). This image digest was used for the December review.

```powershell
docker run -d --rm --name media-qoe-local -e ACCEPT_EULA=Y --memory 4g -p 127.0.0.1:18080:8080 mcr.microsoft.com/azuredataexplorer/kustainer-linux@sha256:5e754cb3edf3b814fd174025139a21ec9564aa686b241b1b6c2e68547afefecf
# Wait for "is answering queries" in docker logs media-qoe-local.
$env:MEDIA_KUSTO_PORT = '18080'
python -m unittest discover -s media -v
docker stop media-qoe-local
```

The engine test creates a fresh database inside the disposable emulator. Nine raw rows include seven original attempts, one duplicate and one unknown schema version. The transactional update policy writes eight normalized rows. Query-time deduplication leaves seven sessions.

| Five-minute window (UTC) | Cohort | Sessions | Failures | Rebuffering | Alert value |
| --- | --- | ---: | ---: | ---: | ---: |
| 12:00 | east/cdn-a | 2 | 0 | 40% | 1 |
| 12:00 | east/cdn-b | 2 | 0 | 0% | 0 |
| 12:00 | east/cdn-c | 1 | 1 | No played or stalled time | 0 |
| 12:05 | east/cdn-a | 2 | 0 | 0% | 0 |

Rebuffering divides total stalled time by total played plus stalled time for the cohort. At least two sessions are required before 10% rebuffering or a 50% failure rate activates the starter rule. These are illustrative thresholds. The alert query returns each cohort's most recent closed five-minute window within the last ten minutes. A silent cohort eventually disappears. Monitor missing telemetry separately if that condition matters.

## Connect a Fabric workspace

1. Use a Fabric capacity and workspace where you can create Eventhouse, Eventstream, Real-Time Dashboard and Activator items. The starter creates an F2 capacity. Supply your capacity administrator identities with `capacity_administrators` (Terraform) or `capacityAdministrators` (Bicep). Assign the workspace to capacity, enable its workspace identity and record its Entra object ID. Obtain the object ID of the trusted sender's managed identity or service principal. The capacity, hub and storage account names must be available in the target environment. [Fabric capacity ARM requirements](https://learn.microsoft.com/azure/templates/microsoft.fabric/2023-11-01/capacities)
2. In Terraform, set `media_qoe = { workspace_identity_id = "...", producer_identity_id = "..." }`. In Bicep, pass `mediaQoE` with `workspaceIdentityId` and `producerIdentityId`. Either path adds the `media-qoe` consumer group to `evh-realtime` and grants receiver and sender access to their respective identities at hub scope. Review the Terraform plan or Bicep deployment before applying. For local infrastructure checks run `terraform -chdir=terraform init`, `terraform -chdir=terraform test` and `python bicep/tests/validate.py --bicep <bicep-executable>`.
3. In the workspace create an Eventhouse and select its KQL database. Record the workspace ID, Eventhouse item ID, database item ID, database name and Eventhouse query URI. Run each blank-line-separated management command in [schema.kql](media/schema.kql) against this database, in order. This creates the raw table, normalized table, update policy and aggregation functions. The schema targets a dedicated database, and reapplying the update policy replaces the policy on `MediaSessions`.
4. Create a Fabric Azure Event Hubs connection for the deployed namespace and `evh-realtime` hub using workspace identity. Record its connection ID. The eventstream body references this connection and requests JSON processed ingestion into `MediaRaw`. [Event Hubs source](https://learn.microsoft.com/fabric/real-time-intelligence/event-streams/add-source-azure-event-hubs?pivots=extended-features) · [Eventstream API](https://learn.microsoft.com/fabric/real-time-intelligence/event-streams/eventstream-rest-api)
5. Render and inspect the create-item bodies. Use an empty output path. Submit the eventstream first, wait for creation and a running source/destination, then submit the dashboard. For a 202 response, poll the operation in the Location header following Retry-After to a terminal status. After an interrupted create, list the workspace items and check their IDs before retrying. [Fabric create-item API](https://learn.microsoft.com/rest/api/fabric/core/items/create-item) · [Dashboard definition](https://learn.microsoft.com/rest/api/fabric/articles/item-management/definitions/kql-dashboard-definition)

```powershell
python media/fabric_items.py --workspace $workspace --house $house --database-id $databaseId --database $database --uri $queryUri --connection $connection --output rendered-media
$uri = "https://api.fabric.microsoft.com/v1/workspaces/$workspace/items"
az rest --method post --uri $uri --resource https://api.fabric.microsoft.com --body '@rendered-media/eventstream.json'
az rest --method post --uri $uri --resource https://api.fabric.microsoft.com --body '@rendered-media/dashboard.json'
```

6. As the authorized producer, pipe `node media/trace.mjs --recent` into `python media/send.py --namespace <namespace>.servicebus.windows.net`. The sender uses DefaultAzureCredential. This mode places the degraded samples in the previous five-minute window and the recovery in the next. To observe a full alert transition, save this output once, send its first five lines, verify the alert, then send the last two. Check timestamps against UTC and allow for ingestion latency. Run `MediaRaw | count` and `MediaQoE(ago(20m), now())` in the database and open the dashboard to see the latest cohorts.
7. On the **Latest completed windows** column chart, select **Set alert**. Group by `Cohort`, monitor `AlertValue` and trigger when it becomes greater than zero. Use a one-minute check if offered, otherwise five minutes. Select the intended Activator item and an approved notification recipient. Verify one notification on entry into the degraded state, then verify recovery to zero after the later window closes. The setting belongs to the target workspace and the generated dashboard includes both the chart and its query. [Create alerts from a Real-Time Dashboard](https://learn.microsoft.com/fabric/real-time-intelligence/data-activator/activator-get-data-real-time-dashboard)

The local run covers the real Kusto query engine, its update policy, the SDK's batch encoding, generated Fabric item references and both Azure infrastructure paths. Fabric item publication, Event Hubs delivery, Activator notifications, identity propagation, browser-specific player behavior and production load require target validation. The article's parallel Blob/Event Grid route and optional HTTP-triggered Azure Function are outside this implementation.
