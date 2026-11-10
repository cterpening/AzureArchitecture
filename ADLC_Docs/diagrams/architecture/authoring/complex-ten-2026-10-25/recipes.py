"""Reviewed compositions for ten distinct Terraform examples; no inferred traffic edges."""
from compose import Scene
import compose

def a(ref): return 'azurerm_'+ref

def symbol(s,key,ref,x,y,label,detail='',parent=None,refs=(),icon=None,width=190):
    return s.symbol(key,a(ref),x,y,label,detail,parent,icon,[a(r) for r in refs],width)

def zone(s,key,rect,label,detail='',tone='service'):
    return s.item(key,'zone',rect,label,detail=detail,tone=tone)

def boundary(s,key,ref,rect,label,detail='',parent=None):
    return s.box(key,a(ref),rect,label,detail,parent)

def proof(blocks,owner,field,target):
    owner,target=a(owner),a(target)
    for block in compose.reader.walk_blocks([blocks[owner]]):
        value=block.attributes.get(field)
        if value and target in value.references:return {'owner':owner,'field':field,'target':target,'source':value.source}
    raise ValueError('Missing reference proof: '+owner+'.'+field+' -> '+target)

def wire(s,b,start,end,label,points,proofs,tone='service'):
    records=[proof(b,*p) for p in proofs]
    s.edge(start,end,label,points,tone,refs=sorted({r['owner'] for r in records}),evidence=records)

def role(s,b,start,end,owner,principal,scope,label,points):
    wire(s,b,start,end,label,points,[(owner,'principal_id',principal),(owner,'scope',scope)],'identity')

def default(f,name):
    row=next((d for d in f['defaults'] if d['name']==name),None)
    return compose.reader.value_text(row['default']) if row and row['default'] else 'required input'

def gaming(f,b):
    s=Scene('overview','Gaming: assets, compute and platform services','Separate service roles; only source-configured relationships receive connectors',f,height=1100)
    zone(s,'edge',(50,175,1460,245),'Global asset delivery','Front Door origin is blob storage; it is not an API or AKS origin')
    symbol(s,'front','cdn_frontdoor_profile.main',135,265,'Azure Front Door','Asset route + storage origin','edge',refs=('cdn_frontdoor_endpoint.game_assets','cdn_frontdoor_origin_group.game_assets','cdn_frontdoor_origin.storage','cdn_frontdoor_route.game_assets'))
    symbol(s,'assets','storage_account.assets',1150,265,'Asset storage','Assets / saves / telemetry','edge',refs=('storage_container.game_assets','storage_container.player_saves','storage_container.telemetry_archive'))
    wire(s,b,'front','assets','Configured Front Door origin hostname references the storage account',[(325,324),(1150,324)],[('cdn_frontdoor_origin.storage','host_name','storage_account.assets')])
    zone(s,'runtime',(50,465,700,380),'Game platform','Infrastructure only; backend request wiring and Kubernetes workloads are absent')
    symbol(s,'apim','api_management.main',120,590,'API Management','Game + player API declarations','runtime',refs=('api_management_api.game_api','api_management_api.player_api'))
    symbol(s,'aks','kubernetes_cluster.main',480,590,'AKS game servers','System + game-server pools','runtime',refs=('kubernetes_cluster_node_pool.game_servers',))
    zone(s,'data',(790,465,720,380),'State and messaging','Service declarations do not prove runtime integration')
    symbol(s,'cosmos','cosmosdb_account.main',820,540,'Cosmos DB','Four game containers','data',refs=('cosmosdb_sql_database.game','cosmosdb_sql_container.players','cosmosdb_sql_container.game_sessions','cosmosdb_sql_container.leaderboard','cosmosdb_sql_container.inventory'))
    symbol(s,'redis','redis_cache.main',1200,540,'Redis cache','Declared cache configuration','data')
    symbol(s,'events','eventhub_namespace.main',820,705,'Event Hubs','Telemetry / matchmaking / audit','data',refs=('eventhub.telemetry','eventhub.matchmaking','eventhub.audit'))
    symbol(s,'pubsub','web_pubsub.main',1200,705,'Web PubSub','Game-events hub','data',refs=('web_pubsub_hub.game_events',))
    s.note(65,940,1430,'What remains unproven','No API-to-AKS backend, workload-to-data connection or game server deployment is inferred from the README. Detailed defaults, policies and complete declarations are in the explorer.')
    overview=s.finish()
    s=Scene('engineering','Gaming: network placement and secret access','AKS subnet membership, NSG bindings and identity grants',f,height=1150)
    boundary(s,'vnet','virtual_network.main',(45,175,900,775),'Game virtual network')
    boundary(s,'aksnet','subnet.aks',(80,270,390,350),'AKS subnet',parent='vnet')
    symbol(s,'aks','kubernetes_cluster.main',180,390,'AKS cluster','Source references this subnet','aksnet')
    boundary(s,'datanet','subnet.data',(520,270,380,220),'Data subnet','No PaaS injection is established','vnet')
    boundary(s,'apimnet','subnet.apim',(520,580,380,220),'APIM subnet','APIM has no subnet reference','vnet')
    symbol(s,'nsg','network_security_group.aks',90,755,'AKS NSG','Associated to AKS subnet','vnet')
    symbol(s,'dns','network_security_group.data',305,755,'Data NSG','Associated to data subnet','vnet')
    symbol(s,'vault','key_vault.main',1120,400,'Key Vault','Secrets excluded')
    symbol(s,'apim','api_management.main',1120,715,'API Management','No VNet placement asserted')
    wire(s,b,'aksnet','nsg','AKS subnet has an explicit NSG association',[(100,620),(100,700),(185,700),(185,755)],[('subnet_network_security_group_association.aks','subnet_id','subnet.aks'),('subnet_network_security_group_association.aks','network_security_group_id','network_security_group.aks')],'control')
    wire(s,b,'datanet','dns','Data subnet has an explicit NSG association',[(710,490),(710,520),(505,520),(505,720),(400,720),(400,755)],[('subnet_network_security_group_association.data','subnet_id','subnet.data'),('subnet_network_security_group_association.data','network_security_group_id','network_security_group.data')],'control')
    role(s,b,'aks','vault','role_assignment.kv_aks_secrets_user','kubernetes_cluster.main','key_vault.main','AKS identity: Key Vault Secrets User',[(370,449),(490,449),(490,550),(1020,550),(1020,459),(1120,459)])
    role(s,b,'apim','vault','role_assignment.kv_apim_secrets_user','api_management.main','key_vault.main','APIM identity: Key Vault Secrets User',[(1215,715),(1215,518)])
    s.note(65,1030,1430,'Placement and access are separate','An NSG-bound subnet does not place Cosmos DB, Redis or APIM inside it. Identity roles do not establish application configuration, private endpoints or effective access.')
    return [overview,s.finish()]

def sap(f,b):
    s=Scene('overview','SAP: application and database infrastructure','Count-based VM families; source references establish placement, not SAP installation',f,height=1180)
    boundary(s,'vnet','virtual_network.main',(45,170,1200,870),'SAP virtual network','Five declared subnets')
    boundary(s,'appnet','subnet.app',(80,260,680,390),'Application subnet',parent='vnet')
    symbol(s,'ascs','linux_virtual_machine.ascs',115,355,'ASCS VM family','Via ASCS network interfaces','appnet',refs=('network_interface.ascs',))
    symbol(s,'apps','linux_virtual_machine.app',495,355,'Application VM family','Via application NICs','appnet',refs=('network_interface.app',))
    symbol(s,'ascslb','lb.ascs',355,520,'ASCS internal LB','Conditional backend binding','appnet',refs=('lb_backend_address_pool.ascs','lb_probe.ascs','lb_rule.ascs'))
    boundary(s,'dbnet','subnet.db',(805,260,400,390),'Database subnet',parent='vnet')
    symbol(s,'hana','linux_virtual_machine.hana',900,355,'HANA VM family','Via HANA network interfaces','dbnet',refs=('network_interface.hana',))
    symbol(s,'hanalb','lb.hana',900,520,'HANA internal LB','Conditional backend binding','dbnet',refs=('lb_backend_address_pool.hana','lb_probe.hana','lb_rule.hana'))
    for target,lb,pts in [('ascs','ascslb',[(355,579),(210,579),(210,473)]),('hana','hanalb',[(995,520),(995,473)])]:
        wire(s,b,lb,target,'Internal LB backend pool is associated with '+target.upper()+' VM network interfaces',pts,[('network_interface_backend_address_pool_association.'+target,'network_interface_id','network_interface.'+target),('network_interface_backend_address_pool_association.'+target,'backend_address_pool_id','lb_backend_address_pool.'+target),('lb_backend_address_pool.'+target,'loadbalancer_id','lb.'+target),('linux_virtual_machine.'+target,'network_interface_ids','network_interface.'+target)],'control')
    boundary(s,'mgmt','subnet.mgmt',(80,700,310,250),'Management subnet','Declared management boundary','vnet')
    boundary(s,'anfnet','subnet.anf',(425,700,370,250),'NetApp subnet','Optional volume declarations','vnet')
    boundary(s,'bastionnet','subnet.bastion',(830,700,375,250),'Bastion subnet','Conditional host','vnet')
    if a('bastion_host.main') in s.rows:symbol(s,'bastion','bastion_host.main',920,795,'Azure Bastion','Conditional','bastionnet')
    symbol(s,'vault','key_vault.main',1300,365,'Key Vault','Network ACL references',width=190)
    s.note(460,810,295,'Volume placement','ANF volumes reference this subnet. Mounts and NFS reachability are not proven.','network')
    s.note(60,1080,1450,'Interpretation','VM families are not expanded from count. NIC bindings support the shown placement; no application-to-HANA request path or clustering behavior is fabricated.')
    overview=s.finish()
    s=Scene('engineering','SAP: HANA storage and availability controls','Declared disk attachments, placement groups and optional shared storage',f,height=1120)
    zone(s,'diskzone',(50,180,650,670),'HANA managed disks','Four disk families; explicit VM attachments',tone='network')
    for key,label,x,y in [('data','Data disks',90,305),('log','Log disks',425,305),('shared','Shared disks',90,615),('backup','Backup disks',425,615)]:
        symbol(s,key,'managed_disk.hana_'+key,x,y,label,'Symbolic disk family','diskzone')
    symbol(s,'hana','linux_virtual_machine.hana',800,455,'HANA VM family','Disk attachment target')
    for key in ['data','log','shared','backup']:
        item=next(i for i in s.data['items'] if i['id']==key);x,y,w,h=item['rect']
        points={'data':[(280,364),(350,364),(350,240),(740,240),(740,480),(800,480)],
                'log':[(615,364),(710,364),(710,500),(800,500)],
                'shared':[(280,674),(350,674),(350,900),(740,900),(740,550),(800,550)],
                'backup':[(615,674),(710,674),(710,530),(800,530)]}[key]
        wire(s,b,key,'hana','HANA '+key+' disk attachment',points,[('virtual_machine_data_disk_attachment.hana_'+key,'managed_disk_id','managed_disk.hana_'+key),('virtual_machine_data_disk_attachment.hana_'+key,'virtual_machine_id','linux_virtual_machine.hana')],'control')
    symbol(s,'ppg','proximity_placement_group.main',1200,265,'Placement group','Referenced by VM families')
    symbol(s,'anf','netapp_account.main',1200,655,'Azure NetApp Files','Optional pool and volumes',refs=('netapp_pool.main','netapp_volume.sapmnt','netapp_volume.hana_data','netapp_volume.hana_log','netapp_volume.hana_shared'))
    wire(s,b,'hana','ppg','HANA VM proximity_placement_group_id reference',[(990,514),(1100,514),(1100,324),(1200,324)],[('linux_virtual_machine.hana','proximity_placement_group_id','proximity_placement_group.main')],'control')
    s.note(65,965,1410,'HA and NFS limits','Internal load balancer rules and probes remain in the configuration explorer. They do not establish a Pacemaker cluster, HANA replication or NetApp mounts. The separate managed-disk attachments are explicit in source.')
    return [overview,s.finish()]

def iot(f,b):
    s=Scene('overview','IoT: ingestion, processing and data destinations','Configured endpoint and stream bindings; no observed device or application traffic',f,height=1160)
    zone(s,'ingress',(40,185,350,720),'Device ingestion','IoT Hub + provisioning')
    symbol(s,'dps','iothub_dps.main',110,275,'Device Provisioning','Linked-hub reference','ingress')
    symbol(s,'hub','iothub.main',110,620,'IoT Hub','Telemetry + twin routes','ingress')
    zone(s,'processing',(440,185,625,720),'Stream processing','Input and output declarations')
    symbol(s,'events','eventhub_namespace.main',470,390,'Event Hubs','Telemetry + alerts','processing',refs=('eventhub.telemetry','eventhub.alerts'))
    symbol(s,'asa','stream_analytics_job.main',815,390,'Stream Analytics','Three output bindings','processing')
    symbol(s,'functions','linux_function_app.main',645,730,'Function app','Configured endpoints','processing')
    zone(s,'destinations',(1110,185,400,720),'Warm and cold data','Logical service grouping')
    symbol(s,'cosmos','cosmosdb_account.main',1210,340,'Cosmos DB','Device state + events','destinations',refs=('cosmosdb_sql_database.iot','cosmosdb_sql_container.device_state','cosmosdb_sql_container.device_events'))
    symbol(s,'storage','storage_account.main',1210,700,'Blob storage','Telemetry + upload containers','destinations',refs=('storage_container.telemetry','storage_container.iothub_uploads'))
    wire(s,b,'dps','hub','DPS linked_hub references IoT Hub; credential value excluded',[(205,393),(205,620)],[('iothub_dps.main','connection_string','iothub.main')])
    wire(s,b,'hub','events','IoT endpoint references an Event Hub authorization rule bound to telemetry',[(300,679),(415,679),(415,449),(470,449)],[('iothub.main','connection_string','eventhub_authorization_rule.iothub_send'),('eventhub_authorization_rule.iothub_send','eventhub_name','eventhub.telemetry')])
    wire(s,b,'events','asa','Stream Analytics input binds telemetry Event Hub to this job',[(660,449),(815,449)],[('stream_analytics_stream_input_eventhub.iothub','eventhub_name','eventhub.telemetry'),('stream_analytics_stream_input_eventhub.iothub','stream_analytics_job_name','stream_analytics_job.main')])
    wire(s,b,'asa','cosmos','Stream Analytics Cosmos output binds device-state container',[(1005,449),(1090,449),(1090,399),(1210,399)],[('stream_analytics_output_cosmosdb.device_state','stream_analytics_job_id','stream_analytics_job.main'),('stream_analytics_output_cosmosdb.device_state','container_name','cosmosdb_sql_container.device_state')])
    wire(s,b,'asa','storage','Stream Analytics blob output binds telemetry container',[(910,508),(910,650),(1090,650),(1090,759),(1210,759)],[('stream_analytics_output_blob.cold_storage','stream_analytics_job_name','stream_analytics_job.main'),('stream_analytics_output_blob.cold_storage','storage_container_name','storage_container.telemetry')])
    s.note(60,1000,1430,'Function behavior remains unverified','The Function app has Event Hubs, IoT Hub and Cosmos app-setting references. Those settings do not establish deployed functions or trigger bindings. Device identities and telemetry records were not collected.')
    overview=s.finish()
    s=Scene('engineering','IoT: application identity and operational settings','Separate management grants from data processing and runtime claims',f,height=1050)
    symbol(s,'functions','linux_function_app.main',140,435,'Function app','System-assigned identity')
    for key,ref,x,y,label,detail in [('events','eventhub_namespace.main',650,220,'Event Hubs','Receiver + sender roles'),('cosmos','cosmosdb_account.main',650,650,'Cosmos DB','Account-level role assignment'),('storage','storage_account.main',1190,220,'Blob storage','Data contributor role'),('vault','key_vault.main',1190,650,'Key Vault','Secrets User role')]:symbol(s,key,ref,x,y,label,detail)
    for target,owner,scope,label,pts in [
        ('events','functions_eventhub_receiver','eventhub_namespace.main','Function identity: Event Hubs Data Receiver',[(330,470),(470,470),(470,279),(650,279)]),
        ('cosmos','functions_cosmosdb','cosmosdb_account.main','Function identity role assignment on Cosmos account; no data-plane claim',[(330,520),(470,520),(470,709),(650,709)]),
        ('storage','functions_storage_blob','storage_account.main','Function identity: Storage Blob Data Contributor',[(235,435),(235,170),(1285,170),(1285,220)]),
        ('vault','functions_keyvault_secrets','key_vault.main','Function identity: Key Vault Secrets User',[(235,553),(235,840),(1285,840),(1285,768)])]:role(s,b,'functions',target,'role_assignment.'+owner,'linux_function_app.main',scope,label,pts)
    s.note(60,945,1420,'Use the configuration explorer for depth','The explorer retains IoT routing conditions, Event Hub partitions and retention, Cosmos partition keys/TTL, Stream Analytics bindings and storage lifecycle settings. Credentials and connection-string values are omitted.')
    return [overview,s.finish()]

def streaming(f,b):
    s=Scene('overview','Streaming analytics: explicit input and output bindings','A source-connected pipeline with unresolved inputs and transformation query',f,height=1060)
    zone(s,'ingest',(50,215,360,420),'Event ingestion','One input Event Hub')
    symbol(s,'events','eventhub_namespace.main',130,375,'Event Hubs','Input + consumer group','ingest',refs=('eventhub.input','eventhub_consumer_group.stream_analytics'))
    symbol(s,'asa','stream_analytics_job.main',660,375,'Stream Analytics','Query references missing local')
    zone(s,'outputs',(1080,180,430,700),'Conditional outputs','No Power BI or Cosmos resource')
    symbol(s,'sql','mssql_database.main',1190,305,'SQL Database','Conditional SQL output','outputs',refs=('mssql_server.main',))
    symbol(s,'storage','storage_account.main',1190,660,'Blob storage','Conditional processed output','outputs',refs=('storage_container.raw','storage_container.processed','storage_container.archived'))
    wire(s,b,'events','asa','Stream input references Event Hub and Stream Analytics job',[(320,434),(660,434)],[('stream_analytics_stream_input_eventhub.main','eventhub_name','eventhub.input'),('stream_analytics_stream_input_eventhub.main','stream_analytics_job_name','stream_analytics_job.main')])
    wire(s,b,'asa','sql','SQL output binds the job to server/database references',[(850,415),(1010,415),(1010,364),(1190,364)],[('stream_analytics_output_mssql.main','stream_analytics_job_name','stream_analytics_job.main'),('stream_analytics_output_mssql.main','database','mssql_database.main')])
    wire(s,b,'asa','storage','Blob output binds the job to processed storage',[(755,493),(755,719),(1190,719)],[('stream_analytics_output_blob.main','stream_analytics_job_name','stream_analytics_job.main'),('stream_analytics_output_blob.main','storage_container_name','storage_container.processed')])
    s.note(65,950,1410,'Do not confuse connectivity with deployability','Numerous variable/local references are undeclared. The transformation query cannot be evaluated from this source. These connectors preserve declared bindings without asserting working event processing.')
    overview=s.finish()
    s=Scene('engineering','Streaming analytics: data and control configuration','SQL server boundary, monitoring and storage declarations',f,height=1030)
    zone(s,'sqlgroup',(50,210,650,560),'SQL service configuration','Logical ownership; no VNet injection',tone='network')
    symbol(s,'server','mssql_server.main',115,355,'SQL logical server','Firewall rule declarations','sqlgroup',refs=('mssql_firewall_rule.azure_services','mssql_firewall_rule.allowed_ips'))
    symbol(s,'db','mssql_database.main',435,570,'SQL Database','SKU and size are unresolved inputs','sqlgroup')
    symbol(s,'asa','stream_analytics_job.main',865,345,'Stream Analytics','Declared job settings')
    symbol(s,'logs','log_analytics_workspace.main',1230,345,'Log Analytics','Diagnostics destination')
    symbol(s,'storage','storage_account.main',1025,705,'Storage account','Raw / processed / archived',refs=('storage_container.raw','storage_container.processed','storage_container.archived','storage_management_policy.main'))
    wire(s,b,'db','server','SQL database server_id reference',[(435,629),(350,629),(350,414),(305,414)],[('mssql_database.main','server_id','mssql_server.main')],'control')
    candidates=[r for r in b if r.startswith('azurerm_monitor_diagnostic_setting.') and any('azurerm_stream_analytics_job.main' in attr.references for n in compose.reader.walk_blocks([b[r]]) for attr in n.attributes.values())]
    if candidates:wire(s,b,'asa','logs','Job diagnostic setting references Log Analytics',[(1055,404),(1230,404)],[(candidates[0].removeprefix('azurerm_'),'target_resource_id','stream_analytics_job.main'),(candidates[0].removeprefix('azurerm_'),'log_analytics_workspace_id','log_analytics_workspace.main')],'dependency')
    s.note(60,925,1430,'Configuration depth','Inspect SQL firewall rules, lifecycle policies, retention and stream error/late-arrival settings in the explorer. Referenced-but-undeclared inputs remain unresolved; no default or transformation is invented.')
    return [overview,s.finish()]

def event_integration(f,b):
    s=Scene('overview','Event integration: delivery and processing boundaries','Event Grid subscriptions, messaging entities and Function app configuration',f,height=1110)
    symbol(s,'grid','eventgrid_topic.main',100,400,'Event Grid topic','Two event subscriptions')
    symbol(s,'function','linux_function_app.eventgrid_processor',610,240,'Event processor','Function endpoint reference')
    symbol(s,'bus','servicebus_namespace.main',610,650,'Service Bus','Events + commands topics',refs=('servicebus_topic.events','servicebus_topic.commands','servicebus_subscription.processor','servicebus_subscription.command_handler'))
    symbol(s,'worker','linux_function_app.servicebus_processor',1165,650,'Message processor','Namespace app setting')
    symbol(s,'storage','storage_account.main',1165,240,'Blob storage','Dead-letter + archive containers',refs=('storage_container.deadletter','storage_container.event_archive'))
    wire(s,b,'grid','function','Event Grid subscription targets Function endpoint',[(290,435),(460,435),(460,299),(610,299)],[('eventgrid_event_subscription.archive','scope','eventgrid_topic.main'),('eventgrid_event_subscription.archive','function_id','linux_function_app.eventgrid_processor')])
    wire(s,b,'grid','bus','Event Grid subscription targets events Service Bus topic',[(290,490),(460,490),(460,709),(610,709)],[('eventgrid_event_subscription.servicebus','scope','eventgrid_topic.main'),('eventgrid_event_subscription.servicebus','service_bus_topic_endpoint_id','servicebus_topic.events')])
    wire(s,b,'grid','storage','Event Grid subscription dead-letter configuration references storage container',[(195,400),(195,165),(1260,165),(1260,240)],[('eventgrid_event_subscription.archive','scope','eventgrid_topic.main'),('eventgrid_event_subscription.archive','storage_account_id','storage_account.main'),('eventgrid_event_subscription.archive','storage_blob_container_name','storage_container.deadletter')],'control')
    wire(s,b,'worker','bus','Function app settings reference Service Bus namespace; no trigger is proven',[(1165,709),(800,709)],[('linux_function_app.servicebus_processor','app_settings','servicebus_namespace.main')])
    s.note(60,950,1410,'Delivery versus application behavior','The archive-named subscription targets a function. Blob archive writes, business processing and trigger bindings require application code or runtime evidence. This scope does not provide those.')
    overview=s.finish()
    s=Scene('engineering','Event integration: identities and unfinished orchestration','Role grants are distinct from implemented messaging or workflow behavior',f,height=1100)
    symbol(s,'eg','linux_function_app.eventgrid_processor',100,250,'Event processor','Function app identity')
    symbol(s,'sb','linux_function_app.servicebus_processor',100,710,'Message processor','Function app identity')
    symbol(s,'bus','servicebus_namespace.main',660,475,'Service Bus','Role-assignment scope')
    symbol(s,'vault','key_vault.main',1200,250,'Key Vault','Secrets User grants')
    symbol(s,'logic','logic_app_workflow.main',1200,710,'Logic App','Workflow shell declaration')
    role(s,b,'eg','bus','role_assignment.servicebus_owner_eg','linux_function_app.eventgrid_processor','servicebus_namespace.main','Event processor identity: Service Bus Data Owner',[(290,309),(470,309),(470,534),(660,534)])
    role(s,b,'sb','bus','role_assignment.servicebus_owner_sb','linux_function_app.servicebus_processor','servicebus_namespace.main','Message processor identity: Service Bus Data Owner',[(290,769),(470,769),(470,574),(660,574)])
    role(s,b,'eg','vault','role_assignment.keyvault_secrets_eg','linux_function_app.eventgrid_processor','key_vault.main','Event processor identity: Key Vault Secrets User',[(195,250),(195,180),(1295,180),(1295,250)])
    role(s,b,'logic','bus','role_assignment.logic_app_servicebus','logic_app_workflow.main','servicebus_namespace.main','Logic App identity has a Service Bus role; no workflow actions are declared',[(1200,769),(1010,769),(1010,534),(850,534)])
    s.note(60,985,1420,'Inspect the messaging controls','Topic/subscription TTL, duplicate detection, dead lettering, retry policies and event filters remain available with source links. Role assignments do not prove least privilege, effective access or a runnable workflow.')
    return [overview,s.finish()]

def api_gateway(f,b):
    s=Scene('overview','API gateway: ingress and internal API tier','Application Gateway references APIM; backend application scope is empty',f,height=1130)
    symbol(s,'public','public_ip.app_gateway',90,190,'Public IP','Gateway frontend reference')
    boundary(s,'vnet','virtual_network.main',(45,400,1170,580),'Application virtual network')
    boundary(s,'ingress','subnet.app_gateway',(85,490,340,390),'Gateway subnet',parent='vnet')
    symbol(s,'gateway','application_gateway.main',155,625,'Application Gateway','WAF configuration','ingress')
    boundary(s,'apinetwork','subnet.apim',(470,490,340,390),'APIM subnet','Internal VNet mode','vnet')
    symbol(s,'apim','api_management.main',540,625,'API Management','User-assigned identity','apinetwork')
    boundary(s,'backend','subnet.backend',(855,490,315,390),'Backend subnet','No backend workload declared','vnet')
    symbol(s,'dns','private_dns_zone.apim',1290,625,'Private DNS zone','Linked to this VNet',width=190)
    wire(s,b,'public','gateway','Application Gateway frontend IP references the public IP resource',[(185,308),(185,350),(360,350),(360,580),(250,580),(250,625)],[('application_gateway.main','public_ip_address_id','public_ip.app_gateway')],'network')
    wire(s,b,'gateway','apim','Backend address pool FQDN list references APIM gateway_url',[(345,684),(540,684)],[('application_gateway.main','fqdns','api_management.main')],'network')
    s.note(935,625,200,'Scope boundary','The backend subnet is declared. No VM, container or Function backend is present.','network')
    s.note(65,1040,1420,'Provider validation still matters','The backend field receives APIM gateway_url. Provider format acceptance, DNS resolution and TLS behavior were not tested. This view shows the source reference without declaring the request path operational.')
    overview=s.finish()
    s=Scene('engineering','API gateway: network controls and identity','NSG associations, APIM identity, Key Vault grants and telemetry',f,height=1120)
    boundary(s,'gatewaynet','subnet.app_gateway',(55,230,325,220),'Gateway subnet')
    symbol(s,'nsg1','network_security_group.app_gateway',500,265,'Gateway NSG','Source rules in explorer')
    boundary(s,'apimnet','subnet.apim',(55,650,325,220),'APIM subnet')
    symbol(s,'nsg2','network_security_group.apim',500,685,'APIM NSG','Source rules in explorer')
    symbol(s,'apim','api_management.main',815,485,'API Management','Identity and logging references')
    symbol(s,'identity','user_assigned_identity.apim',1210,245,'Managed identity','APIM identity_ids')
    symbol(s,'vault','key_vault.main',1210,685,'Key Vault','Role + access-policy declarations')
    wire(s,b,'gatewaynet','nsg1','Gateway subnet NSG association',[(380,324),(500,324)],[('subnet_network_security_group_association.app_gateway','subnet_id','subnet.app_gateway'),('subnet_network_security_group_association.app_gateway','network_security_group_id','network_security_group.app_gateway')],'control')
    wire(s,b,'apimnet','nsg2','APIM subnet NSG association',[(380,744),(500,744)],[('subnet_network_security_group_association.apim','subnet_id','subnet.apim'),('subnet_network_security_group_association.apim','network_security_group_id','network_security_group.apim')],'control')
    wire(s,b,'apim','identity','APIM user-assigned identity reference',[(1005,530),(1100,530),(1100,304),(1210,304)],[('api_management.main','identity_ids','user_assigned_identity.apim')],'identity')
    role(s,b,'identity','vault','role_assignment.apim_key_vault_secrets','user_assigned_identity.apim','key_vault.main','APIM identity: Key Vault Secrets User role assignment',[(1305,363),(1305,685)])
    s.note(65,980,1420,'Controls are declarations','The WAF is enabled with OWASP 3.2 in source; its mode is an input. NSG rules, APIM product subscription requirements and logging settings are available in the explorer. No effective-access or backend health claim is made.')
    return [overview,s.finish()]

def mission(f,b):
    s=Scene('overview','Regional AKS foundations and the missing ingress link','Global services and two regional cluster declarations; no fabricated origin routes',f,height=1120)
    zone(s,'global',(50,180,1460,270),'Global edge','Front Door endpoint and WAF; origin groups, origins and routes are absent')
    symbol(s,'front','cdn_frontdoor_profile.main',190,285,'Azure Front Door','Endpoint declaration only','global',refs=('cdn_frontdoor_endpoint.main',))
    symbol(s,'waf','cdn_frontdoor_firewall_policy.main',1165,285,'Front Door WAF','Security-policy binding','global',refs=('cdn_frontdoor_security_policy.main',))
    wire(s,b,'front','waf','Security policy binds Front Door profile/endpoint to WAF policy',[(380,344),(1165,344)],[('cdn_frontdoor_security_policy.main','cdn_frontdoor_profile_id','cdn_frontdoor_profile.main'),('cdn_frontdoor_security_policy.main','cdn_frontdoor_firewall_policy_id','cdn_frontdoor_firewall_policy.main')],'control')
    zone(s,'primary',(50,515,460,350),'Primary region','Region is an input; not a discovered deployment',tone='network')
    zone(s,'secondary',(550,515,460,350),'Secondary region','Separate AKS resource declaration',tone='network')
    symbol(s,'primaryaks','kubernetes_cluster.primary',185,650,'Primary AKS','System + user pool','primary',refs=('kubernetes_cluster_node_pool.user_primary',))
    symbol(s,'secondaryaks','kubernetes_cluster.secondary',685,650,'Secondary AKS','System pool declaration','secondary')
    symbol(s,'cosmos','cosmosdb_account.main',1215,535,'Cosmos DB','Geo-location blocks declared',refs=('cosmosdb_sql_database.main','cosmosdb_sql_container.events'))
    symbol(s,'events','eventhub_namespace.main',1215,745,'Event Hubs','Health-events entity',refs=('eventhub.health_events',))
    s.note(65,985,1410,'The absent line is meaningful','There is no Front Door origin or route referencing either AKS cluster. Application workloads and cluster-to-data bindings are absent too. Two regional resource blocks do not prove active-active behavior or failover.')
    overview=s.finish()
    s=Scene('engineering','Regional platform: capacity and access details','Pool relationships and global data configuration, with source conflicts retained',f,height=1110)
    zone(s,'p',(50,190,650,560),'Primary cluster configuration','Source roles and pool ownership',tone='network')
    symbol(s,'primary','kubernetes_cluster.primary',120,305,'Primary AKS','Three availability zones','p')
    symbol(s,'user','kubernetes_cluster_node_pool.user_primary',430,590,'User node pool','Autoscaling input range','p')
    wire(s,b,'user','primary','User node pool kubernetes_cluster_id references primary AKS',[(430,649),(350,649),(350,364),(310,364)],[('kubernetes_cluster_node_pool.user_primary','kubernetes_cluster_id','kubernetes_cluster.primary')],'control')
    symbol(s,'vault','key_vault.main',1110,300,'Key Vault','Primary-cluster access policy')
    wire(s,b,'primary','vault','Key Vault access policy object_id references the primary cluster identity',[(310,340),(1110,340)],[('key_vault_access_policy.aks_primary','object_id','kubernetes_cluster.primary'),('key_vault_access_policy.aks_primary','key_vault_id','key_vault.main')],'identity')
    symbol(s,'cosmos','cosmosdb_account.main',1110,680,'Cosmos DB','Failover priorities in explorer')
    s.note(80,850,650,'Declared capacity inputs','Node-count default: '+default(f,'aks_node_count')+'. Pool autoscaling uses the input as minimum and three times the input as maximum; these are not observed node counts.','network')
    s.note(810,930,650,'Source conflicts','Duplicate Log Analytics declarations and undeclared resource-group references remain errors. No monitoring workspace is selected by guessing which duplicate is intended.')
    return [overview,s.finish()]

def mlops(f,b):
    s=Scene('overview','MLOps: workspace, compute and artifact services','Provisioned ML foundations; no training, registration or serving pipeline is declared',f,height=1130)
    zone(s,'compute',(45,200,940,700),'Azure Machine Learning','Workspace and its compute configuration',tone='network')
    symbol(s,'workspace','machine_learning_workspace.main',365,280,'ML workspace','System-assigned identity','compute',refs=('machine_learning_compute_cluster.main','machine_learning_compute_instance.main'))
    proof(b,'machine_learning_compute_cluster.main','machine_learning_workspace_id','machine_learning_workspace.main')
    proof(b,'machine_learning_compute_instance.main','machine_learning_workspace_id','machine_learning_workspace.main')
    s.note(95,560,350,'Training compute','Cluster belongs to this workspace. Minimum '+default(f,'compute_cluster_min_nodes')+', maximum '+default(f,'compute_cluster_max_nodes')+' nodes (input defaults); idle scale-down after PT15M.','network')
    s.note(550,560,350,'Development compute','Compute instance belongs to this workspace. Conditional resource; enablement default: '+default(f,'enable_compute_instance')+'. Size and authentication configuration remain in the explorer.','network')
    zone(s,'artifacts',(1080,180,430,720),'Workspace dependencies','Configuration references; not executed jobs')
    symbol(s,'storage','storage_account.main',1190,270,'Blob storage','Raw / processed / models','artifacts',refs=('storage_container.raw_data','storage_container.processed_data','storage_container.models'))
    symbol(s,'acr','container_registry.main',1190,500,'Container Registry','Workspace registry reference','artifacts')
    symbol(s,'vault','key_vault.main',1190,730,'Key Vault','Workspace vault reference','artifacts')
    for target,field,ref,points in [('storage','storage_account_id','storage_account.main',[(555,339),(1190,339)]),('acr','container_registry_id','container_registry.main',[(555,369),(975,369),(975,559),(1190,559)]),('vault','key_vault_id','key_vault.main',[(460,398),(460,455),(950,455),(950,789),(1190,789)])]:
        wire(s,b,'workspace',target,'Workspace '+field+' reference',points,[('machine_learning_workspace.main',field,ref)])
    s.note(60,1010,1430,'Pipeline boundary','Azure ML infrastructure supports an MLOps design, but no experiment run, model version, managed endpoint, CI/CD workflow or retraining behavior is inferred. The referenced Microsoft architecture covers a wider lifecycle.')
    overview=s.finish()
    s=Scene('engineering','MLOps: workspace and compute identities','Independent role scopes and scaling settings',f,height=1120)
    symbol(s,'workspace','machine_learning_workspace.main',95,275,'ML workspace','Workspace identity',refs=('machine_learning_compute_cluster.main','machine_learning_compute_instance.main'))
    symbol(s,'storage','storage_account.main',680,275,'Blob storage','Identity role scope')
    symbol(s,'acr','container_registry.main',680,695,'Container Registry','Identity role scope')
    symbol(s,'vault','key_vault.main',1220,475,'Key Vault','Workspace identity scope')
    role(s,b,'workspace','storage','role_assignment.aml_workspace_storage','machine_learning_workspace.main','storage_account.main','Workspace identity role on storage',[(285,334),(680,334)])
    s.note(70,580,510,'Separate compute identity','The training cluster has its own managed identity. Source role assignments grant it storage and registry roles; these are separate from the workspace grants shown above. Inspect exact role definitions and scope references in the explorer.','identity')
    role(s,b,'workspace','vault','role_assignment.aml_workspace_key_vault','machine_learning_workspace.main','key_vault.main','Workspace identity role on Key Vault',[(190,275),(190,175),(1140,175),(1140,534),(1220,534)])
    s.note(70,970,1410,'Scaling declarations','Training cluster: minimum '+default(f,'compute_cluster_min_nodes')+', maximum '+default(f,'compute_cluster_max_nodes')+' (input defaults); idle scale-down after PT15M. Compute-instance enablement default: '+default(f,'enable_compute_instance')+'. Role names and scope evidence are in the explorer.')
    return [overview,s.finish()]

def synapse(f,b):
    s=Scene('overview','Synapse: lake storage and compute pools','Source remains Synapse; the original Microsoft article now presents Fabric',f,height=1110)
    zone(s,'lake',(45,210,420,660),'ADLS Gen2 storage','Logical data containers; no ETL pipeline',tone='network')
    symbol(s,'storage','storage_account.main',150,400,'Data lake storage','Raw / curated / workspace files','lake',refs=('storage_data_lake_gen2_filesystem.raw','storage_data_lake_gen2_filesystem.curated','storage_data_lake_gen2_filesystem.synapse'))
    s.note(95,670,325,'Data lifecycle boundary','Filesystem names describe intended layers. No transformation, notebook or loading process is declared.','network')
    symbol(s,'workspace','synapse_workspace.main',680,400,'Synapse workspace','Managed VNet enabled',refs=('synapse_spark_pool.main',))
    zone(s,'pools',(1100,210,410,660),'Analytics compute','Explicit workspace references')
    symbol(s,'sql','synapse_sql_pool.dedicated',1210,320,'Dedicated SQL pool','Conditional; SKU input','pools')
    proof(b,'synapse_spark_pool.main','synapse_workspace_id','synapse_workspace.main')
    s.note(1145,625,320,'Workspace Spark configuration','Small, memory-optimized pool. Autoscale: 3 to 10 nodes; auto-pause: 15 minutes. The pool references this Synapse workspace.','network')
    wire(s,b,'workspace','storage','Workspace storage filesystem reference points to this storage account',[(680,459),(340,459)],[('synapse_workspace.main','storage_data_lake_gen2_filesystem_id','storage_data_lake_gen2_filesystem.synapse'),('storage_data_lake_gen2_filesystem.synapse','storage_account_id','storage_account.main')])
    wire(s,b,'sql','workspace','Dedicated SQL pool belongs to Synapse workspace',[(1210,379),(1010,379),(1010,440),(870,440)],[('synapse_sql_pool.dedicated','synapse_workspace_id','synapse_workspace.main')],'control')
    s.note(60,990,1430,'Private access is not established','The enable_private_endpoints input controls public access, but this module declares no private endpoint. A managed workspace VNet does not prove inbound private access. No Fabric resources are substituted.')
    overview=s.finish()
    s=Scene('engineering','Synapse: identity, network switches and pool settings','Configuration depth without inferred pipelines or private endpoints',f,height=1120)
    symbol(s,'workspace','synapse_workspace.main',95,430,'Synapse workspace','User-assigned identity')
    symbol(s,'identity','user_assigned_identity.main',620,430,'Managed identity','Workspace identity reference')
    symbol(s,'storage','storage_account.main',1210,240,'ADLS Gen2 storage','Storage Blob role scope')
    symbol(s,'vault','key_vault.main',1210,680,'Key Vault','Identity role scope')
    wire(s,b,'workspace','identity','Workspace identity_ids reference',[(285,489),(620,489)],[('synapse_workspace.main','identity_ids','user_assigned_identity.main')],'identity')
    role(s,b,'identity','storage','role_assignment.identity_storage_blob','user_assigned_identity.main','storage_account.main','Managed identity role on storage',[(810,460),(1010,460),(1010,299),(1210,299)])
    role(s,b,'identity','vault','role_assignment.identity_kv','user_assigned_identity.main','key_vault.main','Managed identity role on Key Vault',[(810,520),(1010,520),(1010,739),(1210,739)])
    s.note(70,735,780,'Compute declarations','Spark auto-scale range: 3 to 10 nodes; auto-pause delay: 15 minutes. Dedicated SQL pool enablement default: '+default(f,'enable_dedicated_sql_pool')+'. Pool SKU default: '+default(f,'dedicated_sql_pool_sku')+'.','network')
    s.note(70,960,1430,'Network and monitoring limitations','Public access is the inverse of enable_private_endpoints. The allow-Azure firewall rule is conditional. Duplicate Log Analytics declarations remain conflicts; no workspace winner or private path is invented.')
    return [overview,s.finish()]

def postgres(f,b):
    s=Scene('overview','PostgreSQL: delegated subnet and private DNS','Database service placement is declared; no runtime connectivity or schema discovery',f,height=1100)
    boundary(s,'vnet','virtual_network.main',(50,190,900,650),'Database virtual network','Address space is an input')
    boundary(s,'subnet','subnet.pg',(115,320,760,420),'PostgreSQL delegated subnet','Microsoft.DBforPostgreSQL/flexibleServers','vnet')
    symbol(s,'pg','postgresql_flexible_server.main',390,480,'PostgreSQL server','Zone 1; HA configured by input','subnet',refs=('postgresql_flexible_server_database.app',))
    symbol(s,'dns','private_dns_zone.pg',1180,290,'Private DNS zone','VNet link declaration')
    symbol(s,'vault','key_vault.main',1180,690,'Key Vault','Administrator secret destination')
    wire(s,b,'pg','dns','PostgreSQL private_dns_zone_id reference',[(580,539),(1030,539),(1030,349),(1180,349)],[('postgresql_flexible_server.main','private_dns_zone_id','private_dns_zone.pg')],'network')
    s.note(70,960,1410,'Database depth','The companion explorer includes database collation/charset, server inputs, backup/HA settings and four PostgreSQL tunables. No tables, schemas, rows or file metadata were collected. Administrator secret values are excluded.')
    overview=s.finish()
    s=Scene('engineering','PostgreSQL: availability, authentication and tuning','Exact settings remain linked to source; restoration and effective access are untested',f,height=1170)
    zone(s,'config',(50,190,1020,790),'PostgreSQL configuration','Server and database settings',tone='network')
    symbol(s,'pg','postgresql_flexible_server.main',450,295,'PostgreSQL server','Declared version input','config',refs=('postgresql_flexible_server_configuration.ssl_min_version','postgresql_flexible_server_configuration.log_connections','postgresql_flexible_server_configuration.log_disconnections','postgresql_flexible_server_configuration.log_duration','postgresql_flexible_server_database.app'))
    s.note(90,505,425,'HA and backups','HA-mode default: '+default(f,'ha_mode')+'. Backup retention default: '+default(f,'backup_retention_days')+' days. Geo-redundant-backup default: '+default(f,'geo_redundant_backup')+'.','network')
    s.note(595,505,425,'Authentication','Both Entra authentication and password authentication are enabled in source. No Entra administrator resource is declared. Secret values are excluded.','network')
    s.note(90,755,425,'PostgreSQL tunables','ssl_min_protocol_version = TLSv1.2. log_connections, log_disconnections and log_duration are set to on.','network')
    s.note(595,755,425,'Maintenance and database','Maintenance window: day_of_week 0 at 02:00. Application database uses UTF8 charset and en_US.utf8 collation. Database name is an input.','network')
    symbol(s,'logs','log_analytics_workspace.main',1210,295,'Log Analytics','Conditional monitoring')
    wire(s,b,'pg','logs','PostgreSQL diagnostics target Log Analytics',[(640,354),(1210,354)],[('monitor_diagnostic_setting.pg_diag','target_resource_id','postgresql_flexible_server.main'),('monitor_diagnostic_setting.pg_diag','log_analytics_workspace_id','log_analytics_workspace.main')],'dependency')
    s.note(70,1070,1410,'Recovery boundary','Backup retention and HA inputs describe intended configuration. Failover, restore time, restore-point freshness and connectivity require separate validation against the deployed database.')
    return [overview,s.finish()]

def build(key,facts,blocks):
    return {'gaming-platform':gaming,'sap-platform':sap,'iot-telemetry':iot,'streaming-analytics':streaming,'event-integration':event_integration,'api-gateway-platform':api_gateway,'mission-critical-platform':mission,'mlops-platform':mlops,'synapse-platform':synapse,'postgresql-platform':postgres}[key](facts,blocks)
