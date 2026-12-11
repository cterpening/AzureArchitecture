# Versioned image inference on IoT Edge

Two IoT Edge modules share a deployment image. The camera sends a capture to the inference input through edgeHub. The inference module downloads a verified ONNX artifact named by the desired twin, classifies the picture locally and emits a small prediction to IoT Hub. Updating the desired model changes the classifier without rebuilding the module image. [Microsoft architecture](https://learn.microsoft.com/en-us/azure/architecture/guide/iot/machine-learning-inference-iot-edge)

## Prepare the cloud and device

1. Deploy the starter Terraform, native Bicep or AVM Bicep variant. Set Terraform `edge_models = { account_name = "styourmodels", reader_id = "<host-principal-object-id>", publisher_id = "<publisher-principal-object-id>" }`. The Bicep equivalent is `edgeModels = { accountName: 'styourmodels', readerId: '<object-id>', publisherId: '<object-id>' }`. Choose a unique storage account name. This adds a private `edge-models` container, disables storage shared keys and grants container-scoped Blob Data Reader and Contributor permissions to their respective identities.
2. Provision a Linux IoT Edge 1.6 device against the hub, directly or with an IoT Edge-capable DPS enrollment. Verify the system modules are healthy. The default manifest assumes a VM managed identity accessible from the inference container. For a user-assigned VM identity pass its **client ID** via `--reader-client`. On a physical edge host, configure a supported federated workload credential and mount its token privately into the module. The device identity authenticates to edgeHub independently of Blob. Validate HTTPS/DNS access to the model account from that host and access to the module registry. [IoT Edge supported releases](https://learn.microsoft.com/en-us/azure/iot-edge/support)
3. Create host directories `/var/lib/iotedge/camera`, `/var/lib/iotedge/camera-state`, `/var/lib/iotedge/inference` and `/var/lib/iotedge/feedback`. Grant UID 10001 read permission on camera input and write permission on the camera state and inference directories. Grant the edgeHub container's runtime user write permission on the feedback directory. Restrict other users' access. The camera mount is read-only inside the application.
4. Build the image for the device architecture from this directory and push it to a registry reachable from the device. Resolve the pushed digest and set `INFERENCE_IMAGE` to `registry/repository@sha256:...`. Set any private registry credentials in the edgeAgent runtime configuration. Set `MODEL_ACCOUNT`, `HUB` and `DEVICE` to the deployed names. The commands below require the Azure IoT CLI extension, a publisher identity and permission to manage deployments/module twins in the hub.

```sh
python -m pip install -r requirements-demo.txt
python publish.py --account-url "https://$MODEL_ACCOUNT.blob.core.windows.net" --version v1 --demo v1 > v1.json
python deployment.py --image "$INFERENCE_IMAGE" --account "$MODEL_ACCOUNT" --model v1.json > deployment.json
az iot edge set-modules --hub-name "$HUB" --device-id "$DEVICE" --content deployment.json
az iot hub module-twin show --hub-name "$HUB" --device-id "$DEVICE" --module-id inference --query properties.reported.activeModel
```

The manifest supplies the camera module and both message routes. For an existing camera publisher use `--camera camera-module.json` to override its module definition. The camera output `frames` accepts a UTF-8 JSON message with `frameId`, `capturedAt` in UTC and a base64 PNG/JPEG field named `imageBase64`. For the included camera, place closed image files under the mounted camera directory using a unique capture filename, stable capture mtime and atomic rename. Keep individual files under 150 KiB. The module stores previously submitted filenames durably. Keep source images for the required retention period.

## Update, disconnect and reconcile

1. Wait until the reported version and SHA-256 match `v1.json`, submit a capture, and follow prediction telemetry with `az iot hub monitor-events --hub-name "$HUB" --device-id "$DEVICE" --properties all`.
2. Disconnect the device's upstream network with local edgeHub and the modules running. Add captures and restart inference. The last valid model and unacknowledged predictions survive restart. Once edgeHub acknowledges a prediction it takes responsibility for upstream delivery. Its persistent store-and-forward window is seven days. Size the mounted filesystems for your longest outage and inspect the IoT Edge and host disk metrics.
3. Publish the second artifact with `python publish.py --account-url "https://$MODEL_ACCOUNT.blob.core.windows.net" --version v2 --demo v2 > v2.json`. Set the inference module's desired `model` object to that JSON using the Azure portal Twin editor, or run `az iot hub module-twin update --hub-name "$HUB" --device-id "$DEVICE" --module-id inference --set "properties.desired.model=$(cat v2.json)"` from a POSIX shell. Reconnect the device and wait for the new reported digest. A failed fetch, malformed interface or checksum mismatch leaves the cached model active. A later twin revision can explicitly roll back to an older known digest.
4. Compare feedback by `deviceId`, `frameId`, `eventId`, `modelVersion` and `modelSha256`. Persist deduplication keys in the consuming service. A network failure after acknowledgement can replay the same event ID. The local frame ledger retains the original classification, including across model changes. Set a deployment-specific retention policy before large fleet use.

The two small example graphs highlight bright areas in synthetic images. For a trained model, use `publish.py --file model.onnx --version <release>` with input `pixels` (float32, 1 × 64 normalized grayscale values) and output `defect_probability` (float32, 1 × 1). Validate accuracy, device CPU/memory and real camera preprocessing before operating the model.

## Local drill

With Python 3.13, Docker and a disposable loopback Azurite Blob service, install `requirements-demo.txt` and run `python test_edge.py --azurite-connection "$AZURITE_CONNECTION"`. The drill creates/drops a unique test container and starts a private Mosquitto TLS listener on loopback port 8883. It uploads two actual ONNX graphs, verifies a failed update, closes and reopens SQLite offline, scores real PNG files and uses the Azure IoT Module SDK to deliver all three queued results to an observing MQTT client. The live steps above additionally exercise DPS enrollment, edgeAgent deployment, twin synchronization and cloud feedback on a real device.
