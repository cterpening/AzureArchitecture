"""Pinned, non-evaluating source projection for team documentation."""
import copy
import importlib.util
import json
from pathlib import Path
import re
import sys

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[4]
TOOLKIT=Path('C:/src-IBM/AgenticDevelopment')

def module(name,path):
    spec=importlib.util.spec_from_file_location(name,path)
    result=importlib.util.module_from_spec(spec);sys.modules[name]=result;spec.loader.exec_module(result)
    return result

previous=module('previous_batch',HERE.parent/'complex-ten-2026-10-25/run.py')
compose=previous.compose
compose.HERE=HERE
compose.TIME='2026-10-25T22:00:00Z'
compose.boot(TOOLKIT)
reader=compose.reader
new_recipes=module('next_recipes',HERE/'recipes.py')

EXTRA=set('access account_kind action action_group_id address_prefix allow_forwarded_traffic allow_gateway_transit allow_virtual_network_access allowed_headers allowed_methods allowed_origins amount anonymous_connections_enabled api_management_logger_id application_type asn automatic_failover_enabled bgp_route_propagation_enabled compression_enabled content_type content_types_to_compress create_mode create_option custom_block_response_status_code custom_subdomain_name data_locale date_format days destination_address_prefix destination_addresses destination_fqdn_tags destination_fqdns destination_port_range destination_port_ranges destination_ports direction disable_bgp_route_propagation dns_names dns_prefix dns_servers document_id dotnet_version duration enable enable_authentication enabled_for_deployment enabled_for_disk_encryption enabled_for_template_deployment exportable exposed_headers extended_key_usage file_upload_limit_mb firewall_policy_id https_redirect_enabled indexing_mode interval interval_in_minutes ip_configuration_name ip_rules key_size key_type key_usage length local_auth_enabled lock_level log_client_ip max_age_in_seconds max_chunk_size_in_bytes max_request_body_size_kb max_surge max_throughput maxmemory_delta maxmemory_policy maxmemory_reserved metric_namespace network_security_group_id network_security_group_name network_watcher_name next_hop_in_ip_address next_hop_type node_labels node_taints notify_keyspace_events offer order path_pattern pick_host_name_from_backend_address platform_fault_domain_count platform_update_domain_count private_endpoint_network_policies_enabled product_id proxy_enabled published publisher query_string_caching_behavior redirect_url remote_virtual_network_id resource_group_id retention_in_hours reuse_key revision role_definition_id route_table_id sas_ttl scopes servers session_affinity_enabled shared_access_key_enabled short_name size size_in_tb source_address_prefix source_addresses source_port_range sql_administrator_login start_date start_hour_utc start_time storage_blob_container_name storage_redundancy subject system_events table threat_intel_mode threat_intelligence_mode threshold_type time_format time_grain time_to_live upper url_template use_dotnet_isolated_runtime use_remote_gateways user_event_pattern utc_offset validity_in_months versioning_enabled virtual_network_subnet_ids web_pubsub_id weight workspace_region workspace_resource_id aad_auth_enabled'.split())
SAFE=compose.FIELDS|EXTRA
SAFE.update({'source_address_prefixes','destination_address_prefixes','source_port_ranges','source_application_security_group_ids','destination_application_security_group_ids','partition_key_paths','auto_scaling_enabled'})
SAFE.update(set('private_ip_allocation_method app_service_id display_name detailed_error_messages failed_request_tracing file_system_level retention_in_mb geo_locations url license_type retention_days weekly_retention monthly_retention yearly_retention week_of_year start_ip_address end_ip_address server_name state disabled_alerts server_security_alert_policy_id storage_container_path email_subscription_admins pool_allocation_mode storage_account_authentication_mode node_agent_sku_id evaluation_interval formula target_dedicated_nodes target_low_priority_nodes resize_timeout wait_for_success elevation_level frontend_port_range registry_server ip_range private_dns_resolver_id hostpool_id expiration_date host_pool_id friendly_name load_balancer_type maximum_sessions_allowed application_group_id quota cluster_id extension_type namespace reference_type reference_value sync_interval_in_seconds timeout_in_seconds retry_interval_in_seconds garbage_collection_enabled arc_machine_id read_access_id workspace_name solution_name policy_type policy_definition_id enforcement_mode primary_user_assigned_identity infrastructure_subnet_id container_app_environment_id revision_mode min_replicas max_replicas image cpu memory external_enabled target_port latest_revision percentage nat_gateway_id public_ip_prefix_id prefix_length idle_timeout_in_minutes'.split()))
PUBLIC_SECRET_WORDS={'secret_rotation_enabled','secret_rotation_interval','secret_permissions','password_auth_enabled','shared_access_key_enabled'}
GUID=re.compile(r'(?i)\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b')

def cases():return json.loads((HERE/'cases.json').read_text(encoding='utf-8'))
def icons():return compose.runtime.prepare_icons('C:/src/Azure_Public_Service_Icons',json.loads((HERE/'icons.json').read_text()))
def short(address):return address.removeprefix('azurerm_')

def read(case):
    facts,manifest,blocks=previous.original_catalog(ROOT,case)
    _,payloads=reader.select_sources(ROOT,manifest['sourceDirectory'],'terraform')
    parsed=[]
    for path,text in payloads:parsed+=reader.parse_hcl(text,path)[0]
    sensitive={'var.'+b.labels[0] for b in parsed if b.kind=='variable' and (compose.SECRET.search(b.labels[0]) or b.attributes.get('sensitive',reader.Attribute(False,{})).value is True)}
    changed=True
    while changed:
        changed=False
        for b in parsed:
            if b.kind=='locals':
                for name,v in b.attributes.items():
                    if (compose.SECRET.search(name) or sensitive.intersection(v.references)) and 'local.'+name not in sensitive:
                        sensitive.add('local.'+name);changed=True
    defaults={d['name']:d['default'] for d in facts['defaults']}
    rows={r['address']:r for r in facts['resources']}
    omitted=[];settings=[]
    def project(attr):
        value=reader.project_value(attr,sensitive)
        if GUID.search(reader.value_text(value)):
            return {'state':'sensitive','display':'Literal identifier omitted','references':attr.references,'source':attr.source}
        return value
    def display(value):
        text=reader.value_text(value)
        if value['state']=='expression':
            additions=[]
            for ref in value.get('references',[]):
                if ref.startswith('var.') and defaults.get(ref[4:]) and defaults[ref[4:]]['state']=='literal':
                    additions.append(ref+' default '+reader.value_text(defaults[ref[4:]]))
            if additions:text+=' [INPUT DEFAULT: '+'; '.join(additions)+']'
        return text
    def values(block,address,path):
        result={}
        for key,attr in sorted(block.attributes.items()):
            allow=key in SAFE or (key=='value' and address.startswith('azurerm_postgresql_flexible_server_configuration.'))
            if compose.SECRET.search(key) and key not in PUBLIC_SECRET_WORDS:allow=False
            if key in {'principal_id','object_id','tenant_id','client_id','subscription_id','role_definition_id'} and not attr.expression:allow=False
            if not allow:
                omitted.append({'resource':address,'block':path,'field':key,'reason':'sensitive-or-unprojected','source':attr.source})
                continue
            value=project(attr);result[key]=value
            settings.append({'resource':address,'block':path,'field':key,'value':value,'text':display(value),'source':attr.source})
        if 'app_settings' in block.attributes:
            attr=block.attributes['app_settings']
            if isinstance(attr.value,dict):
                for key,value in sorted(attr.value.items()):
                    if key in compose.SAFE_APP_SETTINGS:
                        safe=project(reader.Attribute(value,attr.source,[],reader.has_expression(value)))
                        settings.append({'resource':address,'block':path+'/app_settings','field':key,'value':safe,'text':display(safe),'source':attr.source})
        return result
    def nested(block,address,path,index):
        named=block.attributes.get('name')
        label=block.labels[0] if block.labels else str(named.value) if named and not named.expression and isinstance(named.value,str) else '@L'+str(block.source['line'])
        current=path+'/'+block.kind+'['+label+']'
        return {'id':reader.stable_id('detail',address,current),'kind':block.kind,'values':values(block,address,current),'source':block.source,'children':[nested(c,address,current,i) for i,c in enumerate(block.children) if c.kind!='lifecycle']}
    for address,row in rows.items():
        block=blocks.get(address)
        if block is None:continue
        row['values']=values(block,address,'resource')
        row['blocks']=[nested(child,address,'resource',i) for i,child in enumerate(block.children) if child.kind!='lifecycle']
        row['dynamicBlocks']=[] # Templates are retained in the nested dynamic/content blocks; never expanded.
    edges={}
    for address,block in blocks.items():
        for child in reader.walk_blocks([block]):
            for field,attr in child.attributes.items():
                for ref in attr.references:
                    if ref not in rows or ref==address:continue
                    eid=reader.stable_id('edge',case['source'],address,ref,field,str(attr.source['line']))
                    edges[eid]={'id':eid,'kind':'deployment-dependency' if field=='depends_on' else 'configured-reference','from':address,'to':ref,'via':address,'detailId':'','source':attr.source,'field':field,'referenceOnly':bool(compose.SECRET.search(field) or field=='app_settings')}
    facts['relationships']=sorted(edges.values(),key=lambda e:e['id'])
    facts['settings']=settings;facts['unprojectedFields']=omitted
    facts['projection']='Team source documentation: reviewed safe settings, nested blocks, source-reference relationships and full declaration coverage. Inputs remain symbolic; defaults are explicitly labeled.'
    manifest['sharedAuthoring']={str(p.relative_to(ROOT)).replace('\\','/'):compose.digest(p.read_bytes()) for p in [HERE.parent/'composed-azure/compose.py',HERE.parent/'composed-azure/recipes.py',HERE.parent/'complex-ten-2026-10-25/run.py',HERE.parent/'complex-ten-2026-10-25/recipes.py']}
    module_set=new_recipes
    scenes=module_set.build(case['id'],facts,blocks)
    return facts,manifest,blocks,scenes

def settings_for(facts,address):return [s for s in facts['settings'] if s['resource']==address]

PRIORITY=['address_space','address_prefixes','private_cluster_enabled','network_plugin','network_plugin_mode','outbound_type','vm_size','node_count','min_count','max_count','sku_name','sku','partition_key_path','default_ttl','throughput','retention_in_days','account_replication_type','public_network_access_enabled','mode','private_ip_address','zone','version','capacity','backup_retention_days','network_policy','enable_auto_scaling','os_disk_size_gb','storage_mb','kind','pool_allocation_mode','target_dedicated_nodes','target_low_priority_nodes','min_replicas','max_replicas','revision_mode','cpu','memory','maximum_sessions_allowed','load_balancer_type','prefix_length','idle_timeout_in_minutes','name']

def highlights(facts,address,limit=6):
    selected=settings_for(facts,address)
    selected=sorted(selected,key=lambda s:(PRIORITY.index(s['field']) if s['field'] in PRIORITY else 999,s['block'],s['field']))
    return [s for s in selected if s['field'] not in {'resource_group_name','location','depends_on','name'} and not s['field'].endswith(('_id','_ids'))][:limit]

def family_groups(facts,icon_map):
    rows={r['address']:r for r in facts['resources']}
    roots={a for a,r in rows.items() if r['resourceType'] in icon_map and r['resourceType'] not in {'azurerm_managed_disk','azurerm_public_ip','azurerm_kubernetes_cluster_node_pool','azurerm_synapse_spark_pool','azurerm_synapse_sql_pool','azurerm_firewall_policy_rule_collection_group'}}
    # Custom aliases identify the actual Cognitive Services resource kinds.
    for a,r in rows.items():
        if r['resourceType']=='azurerm_cognitive_account':roots.add(a)
    owners={a:a for a in roots}
    preferred=['kubernetes_cluster_id','synapse_workspace_id','machine_learning_workspace_id','firewall_policy_id','network_security_group_id','network_security_group_name','route_table_id','virtual_network_name','storage_account_id','storage_account_name','storage_account','account_name','database_name','namespace_name','namespace_id','topic_id','key_vault_id','api_management_name','cognitive_account_id','server_id','stream_analytics_job_name','stream_analytics_job_id','cdn_frontdoor_profile_id','target_resource_id','private_dns_resolver_id','container_app_environment_id','host_pool_id','hostpool_id','app_service_id','cluster_id','scope','virtual_machine_id','network_interface_id','resource_group_name']
    edge_by={a:[] for a in rows}
    for edge in facts['relationships']:edge_by[edge['from']].append(edge)
    for _ in range(len(rows)):
        change=False
        for a in sorted(rows):
            if a in owners:continue
            options=sorted(edge_by[a],key=lambda e:(preferred.index(e['field']) if e['field'] in preferred else 999,e['to']))
            options=[e for e in options if e['field'] in preferred and e['to'] in owners]
            if options:owners[a]=owners[options[0]['to']];change=True
        if not change:break
    groups={a:[] for a in sorted(roots)}
    for address in sorted(rows):groups.setdefault(owners.get(address,'supporting'),[]).append(address)
    return groups
