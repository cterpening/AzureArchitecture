"""Reproducible second composition batch, reusing the frozen first-pilot renderer."""
import argparse
import base64
import importlib.util
import json
from pathlib import Path
import sys

HERE=Path(__file__).resolve().parent
RENDERER=HERE.parent/'composed-azure/compose.py'
spec=importlib.util.spec_from_file_location('compose',RENDERER)
compose=importlib.util.module_from_spec(spec);sys.modules['compose']=compose;spec.loader.exec_module(compose)
compose.HERE=HERE
compose.TIME='2026-10-25T12:00:00Z'
compose.FIELDS.update('server_id delegated_subnet_id private_dns_zone_id zone storage_mb backup_retention_days geo_redundant_backup_enabled mode standby_availability_zone day_of_week start_hour start_minute active_directory_auth_enabled password_auth_enabled collation charset max_size_gb auto_pause_delay_in_minutes min_capacity read_scale zone_redundant maintenance_configuration_name server_version minimum_tls_version infrastructure_encryption_enabled is_hns_enabled access_tier storage_data_lake_gen2_filesystem_id managed_virtual_network_enabled data_exfiltration_protection_enabled synapse_workspace_id node_size node_size_family spark_version min_node_count max_node_count delay_in_minutes machine_learning_workspace_id container_registry_id virtual_machine_size vm_priority scale_down_nodes_after_idle_duration allocation_policy allocation_weight apply_allocation_policy source condition endpoint_names endpoint_type batch_frequency_in_seconds encoding container_name notifications lock_duration max_delivery_count ttl streaming_units compatibility_level events_late_arrival_max_delay_in_seconds events_out_of_order_max_delay_in_seconds events_out_of_order_policy output_error_policy eventhub_name eventhub_consumer_group_name servicebus_namespace stream_analytics_job_name stream_analytics_job_id storage_container_name cosmosdb_sql_database_id database server partition_count message_retention auto_inflate_enabled maximum_throughput_units namespace_name namespace_id topic_id max_delivery_count default_message_ttl lock_duration requires_duplicate_detection duplicate_detection_history_time_window dead_lettering_on_message_expiration max_size_in_megabytes enable_partitioning enable_express service_bus_topic_endpoint_id function_id max_events_per_batch preferred_batch_size_in_kilobytes event_time_to_live max_delivery_attempts subject_begins_with subject_ends_with included_event_types api_management_name api_name path protocols subscription_required service_url virtual_network_type fqdns host_name origin_host_header http_port https_port forwarding_protocol supported_protocols patterns_to_match cdn_frontdoor_profile_id cdn_frontdoor_endpoint_id cdn_frontdoor_origin_group_id cdn_frontdoor_origin_ids cdn_frontdoor_domain_id cdn_frontdoor_firewall_policy_id health_probe request_type interval_in_seconds sample_size successful_samples_required additional_latency_in_milliseconds certificate_name_check_enabled protocol port rule_type firewall_mode rule_set_type rule_set_version public_network_access_enabled ssl_enforcement_enabled subnet_id network_interface_ids availability_set_id proximity_placement_group_id managed_disk_id virtual_machine_id disk_size_gb storage_account_type lun caching enable_floating_ip frontend_port backend_port idle_timeout_in_minutes loadbalancer_id backend_address_pool_ids backend_address_pool_id probe_id network_interface_id frontend_ip_configuration_name private_ip_address storage_quota_in_gb service_level protocol_types account_name pool_name volume_path send listen manage enable_non_ssl_port minimum_tls_version family non_ssl_port_enabled capacity'.split())
original_catalog=compose.catalog
compose.FIELDS.update('start_ip_address end_ip_address tier request_timeout cookie_based_affinity priority frontend_port_name backend_address_pool_name backend_http_settings_name http_listener_name body_bytes sampling_percentage always_log_errors http_correlation_protocol verbosity resource_id authorization_required approval_required subscriptions_limit display_name subscription_id blob_types prefix_match tier_to_cool_after_days_since_modification_greater_than tier_to_archive_after_days_since_modification_greater_than delete_after_days_since_modification_greater_than delete_after_days_since_creation_greater_than enabled public_network_access_enabled'.split())
compose.FIELDS.discard('subscription_id')

def catalog(root,case):
    facts,manifest,blocks=original_catalog(root,case)
    # Reviewed reference-only proofs may use a credential attribute. Never copy its value.
    for address,block in blocks.items():
        for nested in compose.reader.walk_blocks([block]):
            for field,attr in nested.attributes.items():
                if field not in {'connection_string','object_id'}: continue
                for ref in attr.references:
                    if ref not in blocks or ref==address: continue
                    facts['relationships'].append({'id':compose.reader.stable_id('edge',case['source'],address,ref,str(attr.source['line']),field),
                        'kind':'configured-reference','from':address,'to':ref,'via':address,'detailId':'','source':attr.source,'field':field})
    rows={r['address']:r for r in facts['resources']}
    for address,block in blocks.items():
        if block.labels[0]=='azurerm_postgresql_flexible_server_configuration':
            attr=block.attributes.get('value')
            if attr: rows[address]['values']['value']=compose.reader.project_value(attr,set())
        if block.labels[0]=='azurerm_postgresql_flexible_server':
            raw=next((n for n in block.children if n.kind=='authentication'),None)
            safe=next((n for n in rows[address]['blocks'] if n['kind']=='authentication'),None)
            if raw and safe and 'password_auth_enabled' in raw.attributes:
                safe['values']['password_auth_enabled']=compose.reader.project_value(raw.attributes['password_auth_enabled'],set())
    facts['relationships']=sorted({e['id']:e for e in facts['relationships']}.values(),key=lambda e:e['id'])
    manifest['sharedRenderer']={'path':RENDERER.relative_to(root).as_posix(),'sha256':compose.digest(RENDERER.read_bytes())}
    manifest['referenceOrigin']={'path':case['reference']['originFile'],'sha256':compose.digest((root/case['reference']['originFile']).read_bytes())}
    facts['projection']='Ten-case target-owned composition pilot; safe service field projection and complete declaration ledger. No portable all-Azure adapter claim.'
    return facts,manifest,blocks

compose.catalog=catalog

def setup(toolkit):
    compose.boot(toolkit)

def cases(): return json.loads((HERE/'cases.json').read_text(encoding='utf-8'))

def icons(path): return compose.runtime.prepare_icons(path,json.loads((HERE/'icons.json').read_text(encoding='utf-8')))

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--target-root',required=True);p.add_argument('--toolkit-root',required=True)
    p.add_argument('--case',required=True);p.add_argument('--icon-root');p.add_argument('--out');p.add_argument('--preview-json',action='store_true');p.add_argument('--replay')
    a=p.parse_args();root=Path(a.target_root).resolve();toolkit=Path(a.toolkit_root).resolve()
    if root==toolkit or root.is_relative_to(toolkit) or toolkit.is_relative_to(root) or not HERE.is_relative_to(root/'ADLC_Docs'): raise ValueError('Distinct confirmed roots required')
    setup(toolkit);case=next(c for c in cases() if c['id']==a.case)
    pack=compose.runtime.load_packaged_icons(root,a.replay) if a.replay else icons(a.icon_root)
    files=compose.build(root,toolkit,case,pack)
    if a.replay:
        folder=compose.architecture.relative_file(root,a.replay+'/case.json').parent
        saved={p.relative_to(folder).as_posix():p.read_bytes() for p in folder.rglob('*') if p.is_file()}
        if saved!=files: raise ValueError('Source, authoring, runtime, icons or generated bytes differ')
        print(json.dumps({'case':case['id'],'byteIdentical':True,'files':len(files)}))
    elif a.preview_json: print(json.dumps({k:base64.b64encode(v).decode() for k,v in files.items()}))
    else:
        out=compose.architecture.architecture_output(root,a.out)
        for name in sorted(files):print('Planned output: '+str(out/name),flush=True)
        compose.engine.publish_bundle(out,files)
