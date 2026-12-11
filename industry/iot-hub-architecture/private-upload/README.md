# Private IoT device file upload

An internet-connected device asks IoT Hub for one blob upload grant, reads its configured gateway hostname from the device twin, and sends the file over HTTPS to Application Gateway. The gateway preserves the blob path and SAS and sets the backend Host header to the storage account. Linked private DNS resolves that hostname to the Blob private endpoint. The dedicated upload account firewall denies public clients and allows the specific IoT Hub resource instance. The hub uses its system identity and Storage Blob Data Contributor grant. A second private endpoint and DNS zone support IoT clients on the supplied network. Remote devices use the public IoT Hub endpoint to request grants and report completion. [Architecture and packet path](https://learn.microsoft.com/azure/architecture/example-scenario/iot/iot-private-file-upload) · [IoT Hub managed identity](https://learn.microsoft.com/azure/iot-hub/iot-hub-managed-identity)

## Stage and activate

1. Allocate a VNet with two subnets in the deployment region. Reserve one subnet for Application Gateway v2 and one for private endpoints. The network template creates and links private DNS zones for Blob and IoT Hub. Choose a VNet that can link these zones, with routing and any custom DNS forwarding configured. The supplied topology uses the VNet's local private path. Enterprises using hub firewalls can supply their inspected subnets and routes.
2. Provide a public DNS hostname, a user-assigned gateway identity and a versionless Key Vault secret URI for a valid TLS certificate covering that hostname. Grant the identity secret read access and allow the gateway to reach that vault. Use an IoT Hub tier that supports device twins. Configure `privateUpload` using [the Bicep example](config.example.json), or `private_upload` using the matching snake_case keys in [the Terraform input](../terraform/private-upload.tf). Use a globally unique, dedicated StorageV2 account name. The deployment identity needs networking, IoT, Storage, private DNS and role assignment permissions in these scopes.
3. Apply with `activate = false` first. This grants the system identity access without interrupting existing upload settings. Point the upload hostname's DNS A record at the public IP `<storageName>-ip`. Wait for DNS, endpoint approval, Key Vault certificate access, successful gateway probe and RBAC propagation. The gateway's HTTPS health probe accepts Storage 400 or 403 from unsigned probes.
4. Apply with `activate = true`. IoT Hub changes its file upload target to the private `uploads` container using identity-based authentication and 15-minute SAS grants. This second deployment follows the IoT Hub requirement to grant the system-assigned identity access before selecting it. The hub receives the dedicated storage connection string when configuring upload SAS issuance. Protect Terraform state and deployment permissions. Existing files remain in the previous container.
5. From an authorized service identity, set the device twin desired property and supply the same approved gateway to the device. The device registration must exist. Set `IOTHUB_DEVICE_CONNECTION_STRING` through the device's credential store. The sample prints the correlation ID after the SDK accepts the completion notification.

```sh
az iot hub device-twin update --hub-name YOUR_HUB --device-id YOUR_DEVICE --set properties.desired.uploadGatewayHost=uploads.example.net
python -m pip install -r private-upload/requirements.txt
python private-upload/device.py sample.bin --gateway uploads.example.net --storage-host YOUR_ACCOUNT.blob.core.windows.net
```

Inspect Blob Storage from a private network and confirm the device ID, blob name and byte count using the service-facing file notification receiver. Test a direct PUT from an external client using a fresh grant for a disposable blob and confirm HTTP 403. The same signed path must succeed through the approved gateway, and failed device transfers must report the original correlation ID to IoT Hub. [Service SDK file notification receiver](https://learn.microsoft.com/azure/iot-hub/how-to-file-upload)

## Local verification

Run `terraform test` from the Terraform root and `python private-upload/tests/validate.py --bicep PATH_TO_BICEP` from the starter. The application test uses the Azure Blob SDK and Azurite with a real signed grant. A TLS proxy models the gateway. A separate listener models public firewall rejection. The IoT Hub fixture issues grants and translates the device completion into a notification after checking the stored blob. Azure DNS, gateway behavior, IoT Hub's actual notification delivery and resource-instance firewall enforcement require an Azure deployment.

```sh
docker run --rm -d --name iot-upload-test -p 127.0.0.1:18109:10000 mcr.microsoft.com/azure-storage/azurite:3.35.0 azurite-blob --blobHost 0.0.0.0 --skipApiVersionCheck
python -m pip install -r private-upload/requirements.txt
python private-upload/tests/test_upload.py -v
docker stop iot-upload-test
```
