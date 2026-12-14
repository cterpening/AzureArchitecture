"""Sizing steps for Terraform resources without their own estimate row."""

RESOURCE_GUIDANCE = {
    "azapi_resource_action": (
        "Inspect the action target and count resources changed by the deployment separately "
        "from subscription tag updates."
    ),
    "azurerm_aadb2c_directory": (
        "Use sign-in reports to count distinct monthly active users and any separately "
        "metered authentication events under the tenant's plan."
    ),
    "azurerm_application_insights_workbook": (
        "Multiply dashboard sessions by refreshes and measure any billable GB scanned by "
        "workbook queries separately from ingestion."
    ),
    "azurerm_arc_kubernetes_cluster": (
        "Allocate existing host capacity by cluster usage and list additional paid Arc "
        "features enabled on the connected nodes."
    ),
    "azurerm_arc_kubernetes_cluster_extension": (
        "Identify the extension and count only incremental node capacity, licensed features "
        "and telemetry beyond the shared cluster estimate."
    ),
    "azurerm_attestation_provider": (
        "Count monthly attestation requests by operation and identify any applicable meters "
        "separately from the host VM charges."
    ),
    "azurerm_batch_account": (
        "Compare actual pool node-hours by VM size and priority against any listed Batch "
        "compute rows before adding disks, transfers or rendering licenses."
    ),
    "azurerm_bot_channels_registration": (
        "Count messages by channel against the registration tier and size the messaging "
        "endpoint host separately."
    ),
    "azurerm_container_app_environment_dapr_component": (
        "Count Dapr publishes, deliveries and retries against the backing Service Bus "
        "namespace and include its base charge only once."
    ),
    "azurerm_container_registry_task": (
        "Sum build minutes by agent size from task history, including retries, and measure "
        "image storage beyond the registry allowance."
    ),
    "azurerm_dedicated_hardware_security_module": (
        "Obtain the regional device quote for the declared HSM SKU and count provisioned "
        "device-hours including any standby units."
    ),
    "azurerm_dev_center": (
        "Inventory active projects and allocate shared images, networking and management "
        "services once across their environments."
    ),
    "azurerm_dev_center_project": (
        "Count provisioned boxes or environments by size and lifetime and include storage "
        "retained between sessions."
    ),
    "azurerm_dev_test_lab": (
        "Use actual VM counts and shutdown schedules to estimate powered hours by size "
        "and include retained disks."
    ),
    "azurerm_elastic_san_volume": (
        "Compare volume GiB with available SAN capacity and include only expansion beyond "
        "the priced base allocation."
    ),
    "azurerm_elastic_san_volume_group": (
        "Sum member volume sizes across groups once when sizing the parent SAN."
    ),
    "azurerm_email_communication_service": (
        "Use send logs to count outbound emails and total payload MB including attachments."
    ),
    "azurerm_email_communication_service_domain": (
        "Aggregate sends across domains once at the email service and include DNS hosting "
        "only for separately managed zones."
    ),
    "azurerm_eventgrid_domain_topic": (
        "Include this topic's published and delivered events in the parent domain count "
        "and apply the shared allowance once."
    ),
    "azurerm_eventgrid_system_topic": (
        "Measure deliveries, retries and filtering operations from topic metrics and "
        "identify billable operations under the applicable Event Grid tier."
    ),
    "azurerm_healthcare_dicom_service": (
        "Measure monthly imaging data ingested, retained GB and study retrieval traffic "
        "from DICOM service metrics."
    ),
    "azurerm_healthcare_fhir_service": (
        "Record monthly FHIR requests by operation, retained data GB and bulk export volume."
    ),
    "azurerm_healthcare_workspace": (
        "Group FHIR and DICOM usage by workspace and count shared storage and exported "
        "diagnostics once."
    ),
    "azurerm_iot_security_solution": (
        "Inventory protected devices and the enabled Defender plan separately from IoT Hub "
        "messaging capacity."
    ),
    "azurerm_iotcentral_application": (
        "Count active devices and monthly messages by device against the application tier's "
        "included allowance."
    ),
    "azurerm_kubernetes_cluster_extension": (
        "Compare extension CPU and memory requests with spare node capacity and include "
        "only additional node-hours and paid features."
    ),
    "azurerm_kubernetes_flux_configuration": (
        "Inspect the manifests at the configured revision and size workloads by replica "
        "count, resource requests and persistent volume GiB."
    ),
    "azurerm_lab_service_lab": (
        "Sum running seat-hours by VM size from class schedules and session logs including "
        "idle time before shutdown."
    ),
    "azurerm_lab_service_plan": (
        "Apply the plan's shutdown rules to each lab schedule and count seat-hours once "
        "across the linked labs."
    ),
    "azurerm_lighthouse_assignment": (
        "Identify the delegated subscriptions and assign only their share of the managed "
        "service contract and shared tools."
    ),
    "azurerm_lighthouse_definition": (
        "Map delegated roles to the provider agreement and separate management fees from "
        "customer resource usage."
    ),
    "azurerm_linux_web_app": (
        "Compare the app's peak load with spare Linux App Service plan capacity and count "
        "any additional worker-hours once per plan."
    ),
    "azurerm_maps_account": (
        "Convert monthly API calls by operation into the Maps tier's billable transactions "
        "before applying allowances."
    ),
    "azurerm_orbital_spacecraft": (
        "Sum scheduled contact minutes by ground station and band and measure downstream "
        "data volume in GB."
    ),
    "azurerm_proximity_placement_group": (
        "Match group members to the priced VM inventory and adjust only for size or "
        "capacity changes required by placement."
    ),
    "azurerm_redhat_openshift_cluster": (
        "Sum control plane and worker VM hours by size and include applicable OpenShift "
        "fees, disks and ingress."
    ),
    "azurerm_resource_policy_assignment": (
        "Use compliance results to count affected resources and size any remediation jobs "
        "or exported logs separately."
    ),
    "azurerm_shared_image": (
        "Measure retained image GB by published version and replica count in each region."
    ),
    "azurerm_shared_image_gallery": (
        "Aggregate retained image replicas once across definitions and measure cross-region "
        "replication traffic in GB."
    ),
    "azurerm_spring_cloud_active_deployment": (
        "Use deployment history to count overlapping rollout hours without duplicating "
        "the active deployment's replicas."
    ),
    "azurerm_spring_cloud_app": (
        "List running deployments per app and consolidate replica usage under the shared "
        "Spring service plan."
    ),
    "azurerm_spring_cloud_java_deployment": (
        "Multiply running replica-hours by requested vCPU and GiB per replica to size "
        "compute and memory usage."
    ),
    "azurerm_spring_cloud_service": (
        "Compare total app resource-hours with the service plan's included capacity or "
        "size a supported replacement from the same demand."
    ),
    "azurerm_stack_hci_cluster": (
        "Count physical cores by host and apply existing license entitlements before "
        "allocating monthly cluster costs."
    ),
    "azurerm_vmware_private_cloud": (
        "Multiply provisioned hosts by active hours for each cluster SKU and obtain "
        "regional terms including any separate licenses."
    ),
    "mongodbatlas_privatelink_endpoint": (
        "Request the Atlas regional quote and separate vendor charges from Azure private "
        "endpoint hours and traffic."
    ),
    "mongodbatlas_privatelink_endpoint_service": (
        "Match the Atlas binding to its Azure endpoint ID and count endpoint hours and "
        "processed GB once per distinct endpoint."
    ),
}
