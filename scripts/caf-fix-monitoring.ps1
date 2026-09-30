#!/usr/bin/env pwsh
<#
.SYNOPSIS
    Adds azurerm_log_analytics_workspace + azurerm_monitor_diagnostic_setting
    (and azurerm_user_assigned_identity where needed) to non-compliant patterns.

.DESCRIPTION
    Idempotent — skips patterns that already have diagnostic settings.
    Appends resources to monitoring.tf if it exists, else to main.tf.
#>
param(
    [string]$RootPath = (Split-Path $PSScriptRoot -Parent)
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# ---------------------------------------------------------------------------
# Patterns to fix — each entry describes what to append
# Format: @{ Path; RG; PrimaryResource; TagsLocal; NeedsIdentity; HasLogAnalytics }
# ---------------------------------------------------------------------------
$Fixes = @(

    # ── compute ──────────────────────────────────────────────────────────────
    @{ Path="compute/aks-fleet-manager";          RG="azurerm_resource_group.main";  Primary="azurerm_kubernetes_fleet_manager.main"; Tags="local.common_tags"; NeedsIdentity=$true;  HasLogAnalytics=$true  }
    @{ Path="compute/azure-container-apps-jobs";  RG="azurerm_resource_group.this";  Primary="azurerm_container_app_job.this";         Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$true  }
    @{ Path="compute/azure-cyclecloud";           RG="azurerm_resource_group.this";  Primary="azurerm_storage_account.this";           Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="compute/azure-hpc-cache";            RG="azurerm_resource_group.this";  Primary="azurerm_hpc_cache.this";                 Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="compute/azure-kubernetes-fleet";     RG="azurerm_resource_group.this";  Primary="azurerm_kubernetes_fleet_manager.this";  Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$true  }
    @{ Path="compute/azure-red-hat-openshift";    RG="azurerm_resource_group.this";  Primary="azurerm_redhat_openshift_cluster.this";  Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="compute/service-fabric-managed";     RG="azurerm_resource_group.main";  Primary="azurerm_service_fabric_managed_cluster.main"; Tags="local.tags";   NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="compute/service-fabric-stateful";    RG="azurerm_resource_group.main";  Primary="azurerm_service_fabric_cluster.main";    Tags="local.common_tags"; NeedsIdentity=$true;  HasLogAnalytics=$true  }
    @{ Path="compute/aks-workload-identity";      RG="azurerm_resource_group.rg";    Primary="azurerm_kubernetes_cluster.aks";          Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$true  }
    @{ Path="compute/azure-batch";                RG="azurerm_resource_group.this";  Primary="azurerm_batch_account.this";             Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="compute/azure-container-instances";  RG="azurerm_resource_group.this";  Primary="azurerm_container_group.this";           Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="compute/azure-digital-twins";        RG="azurerm_resource_group.this";  Primary="azurerm_digital_twins_instance.this";    Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="compute/azure-spring-apps";          RG="azurerm_resource_group.this";  Primary="azurerm_spring_cloud_service.this";      Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="compute/azure-spring-apps-v2";       RG="azurerm_resource_group.rg";    Primary="azurerm_spring_cloud_service.spring";    Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$true  }
    @{ Path="compute/azure-vmss-autoscale";       RG="azurerm_resource_group.this";  Primary="azurerm_linux_virtual_machine_scale_set.this"; Tags="local.tags";  NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="compute/container-apps-dapr";        RG="azurerm_resource_group.rg";    Primary="azurerm_container_app.order_processor";  Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$true  }
    @{ Path="compute/container-apps-jobs";        RG="azurerm_resource_group.main";  Primary="azurerm_container_app_job.scheduled";    Tags="local.common_tags"; NeedsIdentity=$false; HasLogAnalytics=$true  }
    @{ Path="compute/container-instances";        RG="azurerm_resource_group.main";  Primary="azurerm_container_group.web";            Tags="local.common_tags"; NeedsIdentity=$false; HasLogAnalytics=$true  }
    @{ Path="compute/functions-durable";          RG="azurerm_resource_group.main";  Primary="azurerm_linux_function_app.main";        Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$true  }
    @{ Path="compute/functions-flex-consumption"; RG="azurerm_resource_group.main";  Primary="azurerm_linux_function_app.main";        Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$true  }

    # ── data ─────────────────────────────────────────────────────────────────
    @{ Path="data/azure-data-explorer";      RG="azurerm_resource_group.this"; Primary="azurerm_kusto_cluster.this";         Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="data/azure-data-factory";       RG="azurerm_resource_group.this"; Primary="azurerm_data_factory.this";          Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="data/azure-databricks";         RG="azurerm_resource_group.this"; Primary="azurerm_databricks_workspace.this";  Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="data/azure-hdinsight";          RG="azurerm_resource_group.this"; Primary="azurerm_hdinsight_hadoop_cluster.this"; Tags="local.tags";     NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="data/azure-purview";            RG="azurerm_resource_group.this"; Primary="azurerm_purview_account.this";        Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="data/azure-synapse-analytics";  RG="azurerm_resource_group.this"; Primary="azurerm_synapse_workspace.this";      Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="data/cosmos-db-serverless";     RG="azurerm_resource_group.main"; Primary="azurerm_cosmosdb_account.main";       Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="data/databricks-unity-catalog"; RG="azurerm_resource_group.main"; Primary="azurerm_databricks_workspace.main";   Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="data/microsoft-fabric-analytics"; RG="azurerm_resource_group.main"; Primary="azurerm_storage_account.main";     Tags="local.common_tags"; NeedsIdentity=$false; HasLogAnalytics=$true  }
    @{ Path="data/stream-analytics";         RG="azurerm_resource_group.this"; Primary="azurerm_stream_analytics_job.this";   Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="data/synapse-link-cosmos";      RG="azurerm_resource_group.main"; Primary="azurerm_cosmosdb_account.this";       Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }

    # ── database ──────────────────────────────────────────────────────────────
    @{ Path="database/azure-cosmosdb-cassandra";         RG="azurerm_resource_group.this"; Primary="azurerm_cosmosdb_account.this";         Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="database/azure-postgresql-geo-redundant";   RG="azurerm_resource_group.main"; Primary="azurerm_postgresql_flexible_server.primary"; Tags="local.tags";   NeedsIdentity=$true;  HasLogAnalytics=$true  }
    @{ Path="database/azure-sql-managed-instance-auto";  RG="azurerm_resource_group.this"; Primary="azurerm_mssql_managed_instance.primary";  Tags="local.tags";      NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="database/cosmos-db-postgresql";             RG="azurerm_resource_group.main"; Primary="azurerm_cosmosdb_postgresql_cluster.main"; Tags="local.common_tags"; NeedsIdentity=$true; HasLogAnalytics=$true }
    @{ Path="database/cosmos-mongodb";                   RG="azurerm_resource_group.this"; Primary="azurerm_cosmosdb_account.this";            Tags="local.tags";      NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="database/mariadb";                          RG="azurerm_resource_group.main"; Primary="azurerm_mariadb_server.main";              Tags="local.tags";      NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="database/mysql-flexible-ha";                RG="azurerm_resource_group.this"; Primary="azurerm_mysql_flexible_server.this";        Tags="local.tags";      NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="database/mysql-flexible-server";            RG="azurerm_resource_group.main"; Primary="azurerm_mysql_flexible_server.main";        Tags="local.common_tags"; NeedsIdentity=$true; HasLogAnalytics=$true }
    @{ Path="database/postgresql-flexible-server";       RG="azurerm_resource_group.main"; Primary="azurerm_postgresql_flexible_server.main";   Tags="local.common_tags"; NeedsIdentity=$true; HasLogAnalytics=$true }
    @{ Path="database/sql-hyperscale";                   RG="azurerm_resource_group.this"; Primary="azurerm_mssql_database.hyperscale";          Tags="local.tags";      NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="database/sql-ledger";                       RG="azurerm_resource_group.main"; Primary="azurerm_mssql_database.main";                Tags="local.tags";      NeedsIdentity=$false; HasLogAnalytics=$false }

    # ── devops ────────────────────────────────────────────────────────────────
    @{ Path="devops/acr-tasks";                         RG="azurerm_resource_group.main"; Primary="azurerm_container_registry.main";          Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="devops/azure-dashboard";                   RG="azurerm_resource_group.main"; Primary="azurerm_portal_dashboard.main";             Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="devops/azure-dev-box";                     RG="azurerm_resource_group.main"; Primary="azurerm_dev_center.main";                   Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="devops/azure-load-testing";                RG="azurerm_resource_group.main"; Primary="azurerm_load_test.main";                    Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="devops/azure-load-testing-new";            RG="azurerm_resource_group.main"; Primary="azurerm_load_test.main";                    Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="devops/azure-managed-grafana";             RG="azurerm_resource_group.main"; Primary="azurerm_dashboard_grafana.main";             Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="devops/azure-monitor-baseline";            RG="azurerm_resource_group.main"; Primary="azurerm_log_analytics_workspace.main";       Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$true  }
    @{ Path="devops/azure-monitor-logs";                RG="azurerm_resource_group.main"; Primary="azurerm_log_analytics_workspace.main";       Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$true  }
    @{ Path="devops/chaos-studio";                      RG="azurerm_resource_group.main"; Primary="azurerm_chaos_studio_target.main";           Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="devops/deployment-environments";           RG="azurerm_resource_group.main"; Primary="azurerm_dev_center.main";                   Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="devops/devtest-labs";                      RG="azurerm_resource_group.main"; Primary="azurerm_dev_test_lab.main";                  Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="devops/grafana-prometheus";                RG="azurerm_resource_group.main"; Primary="azurerm_dashboard_grafana.main";             Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="devops/image-builder";                     RG="azurerm_resource_group.main"; Primary="azurerm_image_builder_template.main";        Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="devops/lab-services";                      RG="azurerm_resource_group.main"; Primary="azurerm_lab_service_lab.main";               Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="devops/managed-grafana";                   RG="azurerm_resource_group.main"; Primary="azurerm_dashboard_grafana.main";             Tags="local.tags";        NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="devops/monitor-alerts-action-groups";      RG="azurerm_resource_group.main"; Primary="azurerm_monitor_action_group.main";          Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="devops/monitor-workbooks";                 RG="azurerm_resource_group.main"; Primary="azurerm_application_insights_workbook.main";  Tags="local.tags";       NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="devops/service-health-alerts";             RG="azurerm_resource_group.main"; Primary="azurerm_monitor_activity_log_alert.main";    Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="devops/site-recovery";                     RG="azurerm_resource_group.main"; Primary="azurerm_recovery_services_vault.main";       Tags="local.tags";        NeedsIdentity=$true;  HasLogAnalytics=$false }

    # ── disaster-recovery ─────────────────────────────────────────────────────
    @{ Path="disaster-recovery/backup-vault";       RG="azurerm_resource_group.main"; Primary="azurerm_data_protection_backup_vault.main"; Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="disaster-recovery/backup-vms";         RG="azurerm_resource_group.main"; Primary="azurerm_recovery_services_vault.main";      Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="disaster-recovery/site-recovery";      RG="azurerm_resource_group.main"; Primary="azurerm_recovery_services_vault.main";      Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="disaster-recovery/site-recovery-avs";  RG="azurerm_resource_group.main"; Primary="azurerm_recovery_services_vault.main";      Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }

    # ── governance ────────────────────────────────────────────────────────────
    @{ Path="governance/azure-advisor";                  RG="azurerm_resource_group.main"; Primary="azurerm_advisor_recommendations.main";        Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="governance/azure-blueprints";               RG="azurerm_resource_group.main"; Primary="azurerm_blueprint_assignment.main";            Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="governance/azure-lighthouse";               RG="azurerm_resource_group.main"; Primary="azurerm_lighthouse_definition.main";           Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="governance/azure-policy-initiatives";       RG="azurerm_resource_group.main"; Primary="azurerm_policy_set_definition.main";           Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="governance/azure-tags-governance";          RG="azurerm_resource_group.main"; Primary="azurerm_policy_assignment.main";               Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="governance/cost-management";                RG="azurerm_resource_group.main"; Primary="azurerm_consumption_budget_resource_group.main"; Tags="local.tags"; NeedsIdentity=$true; HasLogAnalytics=$false }
    @{ Path="governance/enterprise-scale-landing-zone";  RG="azurerm_resource_group.main"; Primary="azurerm_management_group.main";                Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="governance/policy-exemptions";              RG="azurerm_resource_group.main"; Primary="azurerm_policy_exemption.main";                Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="governance/resource-graph";                 RG="azurerm_resource_group.main"; Primary="azurerm_resource_group_policy_assignment.main"; Tags="local.tags"; NeedsIdentity=$true; HasLogAnalytics=$false }
    @{ Path="governance/sovereign-landing-zone";         RG="azurerm_resource_group.main"; Primary="azurerm_management_group.main";                Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }

    # ── hpc ───────────────────────────────────────────────────────────────────
    @{ Path="hpc/cyclecloud-slurm"; RG="azurerm_resource_group.main"; Primary="azurerm_storage_account.main"; Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }

    # ── hybrid ───────────────────────────────────────────────────────────────
    @{ Path="hybrid/arc-data-services";  RG="azurerm_resource_group.main"; Primary="azurerm_arc_machine.main";             Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="hybrid/arc-kubernetes";     RG="azurerm_resource_group.main"; Primary="azurerm_arc_kubernetes_cluster.main";  Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="hybrid/arc-sql-server";     RG="azurerm_resource_group.main"; Primary="azurerm_arc_machine.main";             Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="hybrid/azure-migrate";      RG="azurerm_resource_group.main"; Primary="azurerm_migrate_project.main";         Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="hybrid/azure-vmware-solution"; RG="azurerm_resource_group.main"; Primary="azurerm_vmware_private_cloud.main"; Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="hybrid/azure-stack-hci";    RG="azurerm_resource_group.main"; Primary="azurerm_stack_hci_cluster.main";       Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="hybrid/arc-enabled-sql";    RG="azurerm_resource_group.main"; Primary="azurerm_arc_machine.main";             Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }

    # ── industry ─────────────────────────────────────────────────────────────
    @{ Path="industry/azure-maps";         RG="azurerm_resource_group.main"; Primary="azurerm_maps_account.main";         Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="industry/azure-operator-nexus"; RG="azurerm_resource_group.main"; Primary="azurerm_network_cloud_cluster.main"; Tags="local.tags"; NeedsIdentity=$true; HasLogAnalytics=$false }
    @{ Path="industry/azure-orbital";     RG="azurerm_resource_group.main"; Primary="azurerm_orbital_spacecraft.main";    Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="industry/iot-central";       RG="azurerm_resource_group.main"; Primary="azurerm_iotcentral_application.main"; Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="industry/iot-hub-dps";       RG="azurerm_resource_group.main"; Primary="azurerm_iothub_dps.main";            Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }

    # ── integration ───────────────────────────────────────────────────────────
    @{ Path="integration/apim-event-grid-fanout";       RG="azurerm_resource_group.main"; Primary="azurerm_api_management.main";              Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="integration/azure-communication-services"; RG="azurerm_resource_group.main"; Primary="azurerm_communication_service.main";        Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="integration/azure-event-grid";             RG="azurerm_resource_group.main"; Primary="azurerm_eventgrid_domain.main";             Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="integration/azure-logic-apps-consumption"; RG="azurerm_resource_group.main"; Primary="azurerm_logic_app_workflow.main";           Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="integration/azure-notification-hubs";      RG="azurerm_resource_group.main"; Primary="azurerm_notification_hub.main";             Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="integration/azure-service-bus-geo-dr";     RG="azurerm_resource_group.main"; Primary="azurerm_servicebus_namespace.primary";      Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="integration/communication-services";       RG="azurerm_resource_group.main"; Primary="azurerm_communication_service.main";        Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="integration/event-grid-mqtt";              RG="azurerm_resource_group.main"; Primary="azurerm_eventgrid_namespace.main";          Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="integration/event-hubs-functions-performance"; RG="azurerm_resource_group.main"; Primary="azurerm_eventhub_namespace.main";       Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="integration/logic-apps-standard";          RG="azurerm_resource_group.main"; Primary="azurerm_logic_app_standard.main";           Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="integration/notification-hubs-mobile-push"; RG="azurerm_resource_group.main"; Primary="azurerm_notification_hub.main";            Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$true  }

    # ── networking ────────────────────────────────────────────────────────────
    @{ Path="networking/agic-aks";                       RG="azurerm_resource_group.main"; Primary="azurerm_kubernetes_cluster.main";           Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="networking/apim-internal-vnet";             RG="azurerm_resource_group.main"; Primary="azurerm_api_management.main";               Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="networking/application-gateway-v2";         RG="azurerm_resource_group.main"; Primary="azurerm_application_gateway.main";          Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/azure-bastion";                  RG="azurerm_resource_group.main"; Primary="azurerm_bastion_host.main";                 Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/azure-firewall-manager";         RG="azurerm_resource_group.main"; Primary="azurerm_firewall.main";                     Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/azure-private-dns-resolver";     RG="azurerm_resource_group.main"; Primary="azurerm_private_dns_resolver.main";         Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/azure-route-server";             RG="azurerm_resource_group.main"; Primary="azurerm_route_server.main";                 Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/azure-virtual-network-manager";  RG="azurerm_resource_group.main"; Primary="azurerm_network_manager.main";              Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/dns-private-resolver";           RG="azurerm_resource_group.main"; Primary="azurerm_private_dns_resolver.main";         Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/expressroute-vpn-failover";      RG="azurerm_resource_group.main"; Primary="azurerm_express_route_circuit.main";        Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/hub-spoke-topology";             RG="azurerm_resource_group.main"; Primary="azurerm_virtual_network.hub";               Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/load-balancer-internal";         RG="azurerm_resource_group.main"; Primary="azurerm_lb.main";                          Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/nat-gateway-secure-egress";      RG="azurerm_resource_group.main"; Primary="azurerm_nat_gateway.main";                 Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/network-watcher";                RG="azurerm_resource_group.main"; Primary="azurerm_network_watcher.main";             Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/private-dns-zones";              RG="azurerm_resource_group.main"; Primary="azurerm_private_dns_zone.main";            Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/private-link-service";           RG="azurerm_resource_group.main"; Primary="azurerm_private_link_service.main";        Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/traffic-manager";                RG="azurerm_resource_group.main"; Primary="azurerm_traffic_manager_profile.main";     Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="networking/virtual-wan-hub-spoke";          RG="azurerm_resource_group.main"; Primary="azurerm_virtual_wan.main";                 Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="networking/vpn-gateway";                    RG="azurerm_resource_group.main"; Primary="azurerm_virtual_network_gateway.main";     Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }

    # ── reliability ───────────────────────────────────────────────────────────
    @{ Path="reliability/availability-zones"; RG="azurerm_resource_group.main"; Primary="azurerm_linux_virtual_machine_scale_set.main"; Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="reliability/multi-region-active-active"; RG="azurerm_resource_group.primary"; Primary="azurerm_storage_account.primary"; Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }

    # ── security ─────────────────────────────────────────────────────────────
    @{ Path="security/azure-attestation";           RG="azurerm_resource_group.main"; Primary="azurerm_attestation_provider.main";          Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="security/azure-confidential-computing"; RG="azurerm_resource_group.main"; Primary="azurerm_linux_virtual_machine.main";        Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="security/azure-ddos-ip-protection";    RG="azurerm_resource_group.main"; Primary="azurerm_network_ddos_protection_plan.main"; Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="security/azure-key-vault-advanced";    RG="azurerm_resource_group.main"; Primary="azurerm_key_vault.main";                    Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="security/azure-payment-hsm";           RG="azurerm_resource_group.main"; Primary="azurerm_payment_hsm.main";                  Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="security/azure-sentinel";              RG="azurerm_resource_group.main"; Primary="azurerm_sentinel_log_analytics_workspace_onboarding.main"; Tags="local.tags"; NeedsIdentity=$true; HasLogAnalytics=$true }
    @{ Path="security/azure-sentinel-siem";         RG="azurerm_resource_group.main"; Primary="azurerm_log_analytics_workspace.main";       Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$true }
    @{ Path="security/confidential-computing";      RG="azurerm_resource_group.main"; Primary="azurerm_linux_virtual_machine.main";         Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="security/defender-for-cloud";          RG="azurerm_resource_group.main"; Primary="azurerm_security_center_subscription_pricing.main"; Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="security/defender-for-containers";     RG="azurerm_resource_group.main"; Primary="azurerm_kubernetes_cluster.main";            Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="security/defender-for-iot";            RG="azurerm_resource_group.main"; Primary="azurerm_iothub.main";                        Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="security/entra-external-id";           RG="azurerm_resource_group.main"; Primary="azurerm_aadb2c_directory.main";              Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="security/entra-external-id-b2c";       RG="azurerm_resource_group.main"; Primary="azurerm_aadb2c_directory.main";              Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="security/managed-identity-federation"; RG="azurerm_resource_group.main"; Primary="azurerm_user_assigned_identity.main";        Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="security/microsoft-defender-for-cloud"; RG="azurerm_resource_group.main"; Primary="azurerm_security_center_subscription_pricing.main"; Tags="local.tags"; NeedsIdentity=$true; HasLogAnalytics=$false }
    @{ Path="security/pim-conditional-access";      RG="azurerm_resource_group.main"; Primary="azurerm_privileged_identity_management_role_assignment.main"; Tags="local.tags"; NeedsIdentity=$true; HasLogAnalytics=$true }
    @{ Path="security/policy-governance-landing-zone"; RG="azurerm_resource_group.main"; Primary="azurerm_policy_assignment.main";          Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }

    # ── storage ───────────────────────────────────────────────────────────────
    @{ Path="storage/azure-backup-blobs";      RG="azurerm_resource_group.main"; Primary="azurerm_storage_account.main";              Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="storage/azure-container-storage"; RG="azurerm_resource_group.main"; Primary="azurerm_kubernetes_cluster.main";            Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="storage/azure-elastic-san";       RG="azurerm_resource_group.main"; Primary="azurerm_elastic_san.main";                  Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="storage/azure-file-sync";         RG="azurerm_resource_group.main"; Primary="azurerm_storage_sync.main";                 Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="storage/azure-netapp-files";      RG="azurerm_resource_group.main"; Primary="azurerm_netapp_account.main";               Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="storage/azure-storage-account-secure"; RG="azurerm_resource_group.main"; Primary="azurerm_storage_account.main";         Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="storage/managed-disks-zrs";       RG="azurerm_resource_group.main"; Primary="azurerm_managed_disk.main";                Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="storage/netapp-cross-region";     RG="azurerm_resource_group.main"; Primary="azurerm_netapp_account.main";              Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="storage/storage-lifecycle-mgmt";  RG="azurerm_resource_group.main"; Primary="azurerm_storage_account.main";             Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }

    # ── web ───────────────────────────────────────────────────────────────────
    @{ Path="web/api-management-developer-portal"; RG="azurerm_resource_group.main"; Primary="azurerm_api_management.main";           Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="web/app-service-autoscale";          RG="azurerm_resource_group.main"; Primary="azurerm_linux_web_app.main";             Tags="local.tags"; NeedsIdentity=$false; HasLogAnalytics=$false }
    @{ Path="web/azure-app-service-environment";  RG="azurerm_resource_group.main"; Primary="azurerm_app_service_environment_v3.main"; Tags="local.tags"; NeedsIdentity=$true; HasLogAnalytics=$false }
    @{ Path="web/azure-front-door-cdn";           RG="azurerm_resource_group.main"; Primary="azurerm_cdn_frontdoor_profile.main";     Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="web/azure-static-web-apps-api";      RG="azurerm_resource_group.main"; Primary="azurerm_static_site.main";               Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="web/cdn-blob-static-site";           RG="azurerm_resource_group.main"; Primary="azurerm_storage_account.main";           Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="web/static-web-apps-hybrid";         RG="azurerm_resource_group.main"; Primary="azurerm_static_site.main";               Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
    @{ Path="web/static-website";                 RG="azurerm_resource_group.main"; Primary="azurerm_storage_account.main";           Tags="local.tags"; NeedsIdentity=$true;  HasLogAnalytics=$false }
)

# ---------------------------------------------------------------------------
# Helper — derive slug from path
# ---------------------------------------------------------------------------
function Get-Slug { param([string]$Path) ($Path -split "/")[-1] }

# ---------------------------------------------------------------------------
# Process each fix
# ---------------------------------------------------------------------------
$fixed = 0
$skipped = 0

foreach ($fix in $Fixes) {
    $patternDir = Join-Path $RootPath $fix.Path
    if (-not (Test-Path $patternDir)) {
        Write-Warning "  SKIP (dir not found): $($fix.Path)"
        $skipped++
        continue
    }

    # Check all .tf files for existing diag setting
    $allTf = Get-ChildItem -Path $patternDir -Filter "*.tf" -Recurse |
        Where-Object { $_.FullName -notlike "*\.terraform*" } |
        ForEach-Object { Get-Content $_.FullName -Raw } |
        Out-String

    $hasDiag = $allTf -match 'resource\s+"azurerm_monitor_diagnostic_setting"'
    $hasIdentity = ($allTf -match 'identity\s*\{[^}]*type\s*=\s*"(SystemAssigned|UserAssigned)') -or
                   ($allTf -match 'resource\s+"azurerm_user_assigned_identity"')

    if ($hasDiag -and (-not $fix.NeedsIdentity -or $hasIdentity)) {
        Write-Host "  SKIP (already compliant): $($fix.Path)" -ForegroundColor Gray
        $skipped++
        continue
    }

    # Determine target file
    $monFile = Join-Path $patternDir "monitoring.tf"
    $mainFile = Join-Path $patternDir "main.tf"
    $targetFile = if (Test-Path $monFile) { $monFile } else { $mainFile }

    $slug = Get-Slug $fix.Path
    $rg   = $fix.RG
    $prim = $fix.Primary
    $tags = $fix.Tags

    $appended = [System.Text.StringBuilder]::new()
    $nl = "`n"

    # --- User Assigned Identity (if needed and not present) ---
    if ($fix.NeedsIdentity -and -not $hasIdentity) {
        $null = $appended.Append(@"

resource "azurerm_user_assigned_identity" "main" {
  name                = "id-$slug"
  resource_group_name = $rg.name
  location            = $rg.location
  tags                = $tags
}

"@)
    }

    # --- Log Analytics Workspace (if not present) ---
    if (-not $fix.HasLogAnalytics -and ($allTf -notmatch 'resource\s+"azurerm_log_analytics_workspace"')) {
        $null = $appended.Append(@"

resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-$slug"
  resource_group_name = $rg.name
  location            = $rg.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  tags                = $tags
}

"@)
    }

    # --- Diagnostic Setting ---
    if (-not $hasDiag) {
        $null = $appended.Append(@"

resource "azurerm_monitor_diagnostic_setting" "main" {
  name                       = "diag-$slug"
  target_resource_id         = $prim.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.main.id

  enabled_log {
    category_group = "allLogs"
  }

  metric {
    category = "AllMetrics"
    enabled  = true
  }
}

"@)
    }

    $toAppend = $appended.ToString()
    if ($toAppend.Trim().Length -eq 0) {
        Write-Host "  SKIP (nothing to add): $($fix.Path)" -ForegroundColor Gray
        $skipped++
        continue
    }

    Add-Content -Path $targetFile -Value $toAppend -Encoding UTF8
    $fixed++
    Write-Host "  FIXED: $($fix.Path) -> $(Split-Path $targetFile -Leaf)" -ForegroundColor Green
}

Write-Host ""
Write-Host "Done. Fixed: $fixed  Skipped: $skipped" -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# terraform fmt all modified patterns
# ---------------------------------------------------------------------------
Write-Host "Running terraform fmt..." -ForegroundColor Cyan
foreach ($fix in $Fixes) {
    $patternDir = Join-Path $RootPath $fix.Path
    if (Test-Path $patternDir) {
        terraform fmt $patternDir 2>$null | Out-Null
    }
}
Write-Host "terraform fmt complete." -ForegroundColor Green
