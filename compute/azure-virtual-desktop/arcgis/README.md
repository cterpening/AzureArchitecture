# ArcGIS Pro on Azure Virtual Desktop

Use this profile with a dedicated host pool for GIS users. It selects a versioned Azure Compute Gallery image for every session host, defaults to the NVIDIA A10-backed `Standard_NV12ads_A10_v5` size, sets Windows client licensing and grants one Microsoft Entra group the Desktop Virtualization User role on the desktop application group. Turning the profile on for existing hosts changes the OS image and can replace VMs. Drain and preserve user profiles before a rollout. [Azure reference architecture](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/data/esri-arcgis-azure-virtual-desktop) · [AVD built-in roles](https://learn.microsoft.com/en-us/azure/virtual-desktop/rbac)

1. Publish a generalized Windows 11 Enterprise multi-session image that includes the licensed ArcGIS Pro release approved for your Enterprise backend, the Azure-supported graphics driver and an ArcGIS Pro Python environment. Replicate the image version to the deployment region. Confirm regional GPU quota, AVD eligibility, ArcGIS Pro Named User entitlement and any required extensions. Preserve user profiles outside the disposable hosts.
2. In native or AVM Terraform set `arcgis_pro` to the object below. For either Bicep entry point pass the same fields in `arcgisPro`. Supply a fixed image version. Optionally set `vm_size` to a suitable supported graphics VM size. Omitting the profile deploys the starter's standard Windows desktop.
3. Join hosts to the identity system used by the host pool. For Microsoft Entra joined hosts, configure the applicable Windows sign-in RBAC assignment, host-pool RDP settings, and SSO. Register the hosts with the pool using its short-lived token and Microsoft's signed installers. Verify the broker reports them Available. [Registration helper](../session-hosts/Register-SessionHost.ps1) · [Microsoft Entra joined session hosts](https://learn.microsoft.com/en-us/azure/virtual-desktop/azure-ad-joined-session-hosts)
4. Provide routed DNS and trusted HTTPS from the hosts to your existing ArcGIS Enterprise portal and its federated feature server. Set ArcGIS Pro's active portal and assign the test editor permission on the feature layer. Publish a project with an unjoined feature-service layer pointing directly at the numeric layer endpoint. Reserve a geometry-bearing object and an editable string field solely for the drill. Serialize drills on that object. Keep the project, ArcGIS Enterprise tier, enterprise geodatabase, identity, licenses and publisher-managed imagery in your deployment inventory.

```json
{
  "gallery_image_version_id": "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/images/providers/Microsoft.Compute/galleries/desktop/images/arcgis/versions/4.2.1",
  "desktop_group_object_id": "00000000-0000-0000-0000-000000000019"
}
```

## Licensed session check

Use Windows App to open the assigned full desktop. Record the AVD broker user session and session host. Sign in to ArcGIS Pro, open the project, render the layer and confirm the expected feature is visible. From that user's ArcGIS Pro Python command prompt, run the following command for the reserved test object. Omit `--expected` when the field is initially null.

```powershell
python feature_edit.py --project C:\GIS\Surveys.aprx --map Surveys --layer Inspections --portal https://enterprise.example.test/portal --layer-url https://gis.example.test/gis/rest/services/QA/FieldSurveys/FeatureServer/0 --oid 11 --field qa --expected prior-run --marker gis-017 --receipt gis-017.json
```

The probe opens that project with ArcPy, checks the licensed product, signed-in portal, map and layer, exchanges the portal token for a federated-server token, reads the existing feature and sends an attribute-only edit. It rereads the feature and checks its object ID, saved value and unchanged geometry. Retrying the same marker avoids a second edit. An unexpected initial value stops the drill. Independently refresh the layer in Pro and in a second authorized session. Record the receipt, portal and service versions, refreshed field value, broker host, graphics renderer and profile persistence. Never capture tokens or registration secrets in the evidence. The ArcPy API and service operations are documented by Esri. [GetSigninToken](https://pro.arcgis.com/en/pro-app/latest/arcpy/functions/getsignintoken.htm) · [Federated token exchange](https://developers.arcgis.com/rest/users-groups-and-items/generate-token/) · [Feature layer applyEdits](https://developers.arcgis.com/rest/services-reference/enterprise/apply-edits-feature-service-layer/)

## Offline verification

Run `terraform test` in each Terraform root after initialization. Run `python arcgis/tests/test_infrastructure.py --bicep <bicep-cli>` and `python -m unittest discover -s arcgis/tests -p test_feature.py -v` from the starter. The ARM snapshots check the image, size, licensing field, role scope, original default and rejection of a mutable version. The feature test uses a SQLite-backed layer fixture to check a durable update, safe retry, changed geometry, stale data, token audience and project selection. Licensed Pro, AVD brokering, GPU rendering and the federated Enterprise backend require the live session check above.
