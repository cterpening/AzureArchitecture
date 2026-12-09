# Send device telemetry to Event Hubs with JMeter

This example implements the producer in Microsoft’s custom JMeter plugin architecture. The Java sampler sends deterministic device readings to one Azure Event Hubs entity over HTTPS. Each JMeter sample covers token acquisition and one send. HTTP 201 counts as success. The supplied plan sends three events from one device on one engine. The downstream Azure Function, application databases and IoT Hub variant are separate workloads. [Architecture Center design](https://learn.microsoft.com/en-us/azure/architecture/guide/testing/load-testing/load-testing-with-custom-plugins) · [Microsoft sample plugin](https://github.com/Azure-Samples/load-testing-jmeter-plugins/tree/8486ac78a006333799dad386f2a6b44ff15af34c) · [Event Hubs REST authentication](https://learn.microsoft.com/en-us/rest/api/eventhub/get-azure-active-directory-token)

## Build and run locally

Use Java 17, Maven 3.9 and Apache JMeter 5.6.3. From this directory, run the following commands with the path to an extracted JMeter distribution. Maven downloads the pinned dependencies on the first build.

```sh
mvn clean package
java tests/Fixture.java /path/to/apache-jmeter-5.6.3
```

The fixture starts two loopback routes and launches real JMeter against the packaged JMX. It emulates a managed identity endpoint, checks the Event Hubs token audience and verifies three bearer-authenticated JSON bodies, including device IDs, sequence numbers and temperatures. The receiver returns 201 twice and 503 once. The fixture checks each result in JMeter’s output. An expected error rate of one third demonstrates that an unsuccessful send appears in the test results. The fixture accepts only its synthetic token and can run with external networking disabled after the build.

`target/azure-load-test/` contains the deployable JAR, JMX and YAML. The plugin bundles its Azure Identity runtime and uses the engine’s JMeter classes. Azure Load Testing accepts a custom JAR as a configuration file and currently runs JMeter 5.6.3. [Custom plugin deployment](https://learn.microsoft.com/en-us/azure/load-testing/how-to-use-jmeter-plugins) · [Supported JMeter version](https://learn.microsoft.com/en-us/azure/app-testing/load-testing/resource-jmeter-support)

## Grant the engine access

Configure the optional target on the parent Terraform or Bicep starter. Supply the existing Event Hub’s same-tenant subscription ID, resource group, namespace name and entity name. Terraform accepts the following tfvars object.

```hcl
event_hub_target = {
  subscription_id = "00000000-0000-4000-8000-000000000001"
  resource_group  = "rg-events"
  namespace       = "contoso-events"
  name            = "telemetry"
}
```

Bicep accepts `eventHubTarget` with the corresponding fields `subscriptionId`, `resourceGroup`, `namespace` and `name`. Both implementations assign **Azure Event Hubs Data Sender** to the load test resource’s system-assigned identity at the individual event hub. The deployer needs role-assignment permission there. Use the `event_hub_environment` Terraform output or `eventHubEnvironment` Bicep output for the engine variables. Confirm the managed engine can reach the namespace and allow time for Azure role propagation. [Azure Event Hubs built-in roles](https://learn.microsoft.com/en-us/azure/role-based-access-control/built-in-roles/analytics#azure-event-hubs-data-sender)

## Create the test definition

Use these commands with an authorized Azure Load Testing resource and existing target. The create command uploads the bundle and sets the namespace and entity on the engine. In the example, shell variables contain the load test resource name, its resource group, and the two output values above.

```sh
az load test create --load-test-resource "$LOAD_TEST_RESOURCE" --resource-group "$LOAD_TEST_RG" \
  --test-id event-hubs-device-events --load-test-config-file target/azure-load-test/loadtest.yaml \
  --env EVENTHUB_NAMESPACE="$EVENTHUB_NAMESPACE" EVENTHUB_NAME="$EVENTHUB_NAME"
```

The YAML selects the engine’s system identity. The sampler obtains an Entra token for `https://eventhubs.azure.net/.default` and sends each event to the designated Azure public-cloud namespace and event hub. Start a run from the test definition when the target and test window are approved. The production configuration fails the run if any sample fails. [Azure CLI test commands](https://learn.microsoft.com/en-us/cli/azure/load/test) · [Test YAML reference](https://learn.microsoft.com/en-us/azure/app-testing/load-testing/reference-test-config-yaml)

Review successful sends, error percentage and response time in the test results. Compare the run window with the namespace’s `IncomingMessages` and `ThrottledRequests` metrics, filtering by `EntityName`. Establish workload-specific latency targets with a representative run. These fixture timings do not establish a cloud performance baseline. [Event Hubs metrics](https://learn.microsoft.com/en-us/azure/event-hubs/monitor-event-hubs-reference)
