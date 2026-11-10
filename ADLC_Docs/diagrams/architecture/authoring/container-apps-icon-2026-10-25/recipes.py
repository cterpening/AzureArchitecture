"""Reviewed source selections for ten additional cases; source bindings, not traffic."""
import heapq
import compose
from compose import Scene

def a(ref):return 'azurerm_'+ref
def card(s,key,ref,x,y,label,children=(),parent=None,icon=None):
    return s.symbol(key,a(ref),x,y,label,'Declared source configuration',parent,icon,[a(c) for c in children],230)
def box(s,key,ref,rect,label,parent=None):return s.box(key,a(ref),rect,label,parent=parent)
def zone(s,key,rect,label):return s.item(key,'zone',rect,label)
def note(s,title,body):s.note(40,900,1480,title,body)
def proof(blocks,owner,field,target):
    owner,target=a(owner),a(target)
    for block in compose.reader.walk_blocks([blocks[owner]]):
        value=block.attributes.get(field)
        if value and target in value.references:return {'owner':owner,'field':field,'target':target,'source':value.source}
    raise ValueError('Missing source binding: '+owner+'.'+field+' -> '+target)

def route(scene,start,end):
    """Route orthogonal lines around service cards in this saved composition."""
    items={i['id']:i for i in scene.data['items']}
    obstacles=[(i['rect'][0]-12,i['rect'][1]-12,i['rect'][0]+i['rect'][2]+12,i['rect'][1]+i['rect'][3]+12) for i in items.values() if i['kind']=='symbol']
    def ports(item):
        x,y,w,h=item['rect'];d=18 if item['kind']=='symbol' else 0
        return [((x-d,y+h/2),(x,y+h/2)),((x+w+d,y+h/2),(x+w,y+h/2)),((x+w/2,y-d),(x+w/2,y)),((x+w/2,y+h+d),(x+w/2,y+h))]
    starts=ports(items[start]);ends=ports(items[end]);xs={25,scene.data['width']-25};ys={150,scene.data['height']-80}
    for l,t,r,b in obstacles:xs.update([l,r]);ys.update([t,b])
    for pos,_ in starts+ends:xs.add(pos[0]);ys.add(pos[1])
    xs=sorted(xs);ys=sorted(ys)
    def clear(p,q):
        for l,t,r,b in obstacles:
            if p[0]==q[0] and l<p[0]<r and max(min(p[1],q[1]),t)<min(max(p[1],q[1]),b):return False
            if p[1]==q[1] and t<p[1]<b and max(min(p[0],q[0]),l)<min(max(p[0],q[0]),r):return False
        return True
    nodes={(x,y):(ix,iy) for ix,x in enumerate(xs) for iy,y in enumerate(ys) if not any(l<x<r and t<y<b for l,t,r,b in obstacles)}
    goals={pos:actual for pos,actual in ends if pos in nodes};queue=[];cost={};prev={};origin={}
    for pos,actual in starts:
        if pos not in nodes:continue
        state=(pos,0);cost[state]=0;origin[state]=actual;heapq.heappush(queue,(0,pos,0))
    finish=None
    while queue:
        distance,pos,direction=heapq.heappop(queue);state=(pos,direction)
        if distance!=cost[state]:continue
        if pos in goals:finish=state;break
        ix,iy=nodes[pos]
        for nx,ny,nd in [(ix-1,iy,1),(ix+1,iy,1),(ix,iy-1,2),(ix,iy+1,2)]:
            if not(0<=nx<len(xs) and 0<=ny<len(ys)):continue
            q=(xs[nx],ys[ny]);target=(q,nd)
            if q not in nodes or not clear(pos,q):continue
            score=distance+abs(q[0]-pos[0])+abs(q[1]-pos[1])+(25 if direction and direction!=nd else 0)
            if score<cost.get(target,float('inf')):
                cost[target]=score;prev[target]=state;origin[target]=origin[state];heapq.heappush(queue,(score,q,nd))
    if finish is None:raise ValueError('No card-safe route '+start+' -> '+end)
    path=[goals[finish[0]],finish[0]];current=finish
    while current in prev:current=prev[current];path.append(current[0])
    path.append(origin[finish]);path.reverse();clean=[]
    for point in path:
        if clean and point==clean[-1]:continue
        while len(clean)>1 and (clean[-2][0]==clean[-1][0]==point[0] or clean[-2][1]==clean[-1][1]==point[1]):clean.pop()
        clean.append(point)
    return clean

def wire(s,b,start,end,label,proofs,tone='service'):
    evidence=[proof(b,*p) for p in proofs]
    s.edge(start,end,label,route(s,start,end),tone,refs=sorted({e['owner'] for e in evidence}),evidence=evidence)
def direct(s,b,start,end,owner,field,target,label,tone='service'):wire(s,b,start,end,label,[(owner,field,target)],tone)
def role(s,b,start,end,owner,principal,scope,label):
    wire(s,b,start,end,label,[(owner,'principal_id',principal),(owner,'scope',scope)],'identity')
def scene(key,title,f):return Scene(key,title,'Source-declared relationships; inspect configuration sheets for exact values',f,width=1600,height=1080)

def devops(f,b):
    s=scene('overview','Application hosting: plan, web app and staging slot',f)
    zone(s,'hosting',(45,175,860,660),'Application hosting / logical grouping')
    card(s,'plan','service_plan.main',90,310,'App Service plan')
    card(s,'app','linux_web_app.main',550,310,'Production web app')
    card(s,'slot','linux_web_app_slot.staging',550,665,'Staging slot')
    card(s,'sql','mssql_server.main',1190,260,'SQL logical server',('mssql_database.main',))
    card(s,'storage','storage_account.main',1190,650,'Artifact and backup storage',('storage_container.artifacts','storage_container.logs','storage_container.backups'))
    direct(s,b,'app','plan','linux_web_app.main','service_plan_id','service_plan.main','Web app service_plan_id reference','control')
    direct(s,b,'slot','app','linux_web_app_slot.staging','app_service_id','linux_web_app.main','Conditional staging slot is bound to the web app','control')
    direct(s,b,'sql','app','mssql_server.main','object_id','linux_web_app.main','SQL Azure AD administrator object_id references the web app identity','identity')
    role(s,b,'app','storage','role_assignment.app_service_storage_blob_contributor','linux_web_app.main','storage_account.main','Web app identity: Storage Blob Data Contributor')
    note(s,'Scope','The selected Terraform provisions application hosting and dependencies. Pipeline YAML, release execution, slot swaps and a working SQL connection are outside this source document.')
    first=s.finish();s=scene('engineering','Application access: Key Vault, SQL and observability',f)
    card(s,'app','linux_web_app.main',90,300,'Web app identity')
    card(s,'slot','linux_web_app_slot.staging',90,690,'Staging slot identity')
    card(s,'vault','key_vault.main',650,460,'Key Vault')
    card(s,'sql','mssql_database.main',1230,250,'SQL Database')
    card(s,'insights','application_insights.main',1230,670,'Application Insights',('application_insights_standard_web_test.main',))
    role(s,b,'app','vault','role_assignment.app_service_kv_secrets_user','linux_web_app.main','key_vault.main','Web app identity: Key Vault Secrets User')
    role(s,b,'slot','vault','role_assignment.slot_kv_secrets_user','linux_web_app_slot.staging','key_vault.main','Slot identity: Key Vault Secrets User')
    role(s,b,'app','sql','role_assignment.app_service_sql_db_contributor','linux_web_app.main','mssql_database.main','Web app SQL DB Contributor role; not a database-user grant')
    direct(s,b,'app','insights','linux_web_app.main','app_settings','application_insights.main','App-setting reference to Application Insights; literal values excluded','dependency')
    note(s,'Configuration depth','Companion sheets include SQL firewall ranges, retention policies, web runtime/TLS, autoscale rules and alert thresholds. Undeclared local.environment remains a source error.')
    return [first,s.finish()]

def batch(f,b):
    s=scene('overview','Batch: account, conditional pool networking and storage',f)
    box(s,'vnet','virtual_network.main',(45,180,640,600),'Conditional virtual network')
    box(s,'subnet','subnet.batch',(85,320,550,350),'Batch pool subnet',parent='vnet')
    card(s,'batch','batch_account.main',850,315,'Batch account + pool',('batch_pool.main',))
    card(s,'acr','container_registry.main',1250,315,'Container Registry')
    card(s,'storage','storage_account.main',850,700,'Batch storage',('storage_container.containers',))
    direct(s,b,'batch','subnet','batch_pool.main','subnet_id','subnet.batch','Pool network_configuration template references this subnet; conditional','control')
    direct(s,b,'batch','acr','batch_pool.main','registry_server','container_registry.main','Pool container registry_server references ACR; container template is conditional')
    direct(s,b,'batch','storage','batch_account.main','storage_account_id','storage_account.main','Batch account storage_account_id reference')
    note(s,'Pool detail','The Batch pool is documented with its account and on a dedicated settings sheet. VM image, fixed/automatic scaling templates, endpoint ports and identity remain source definitions; no jobs or tasks are inventoried.')
    first=s.finish();s=scene('engineering','Batch: pool identity and explicit data-access grants',f)
    card(s,'id','user_assigned_identity.batch_pool',90,460,'Pool managed identity')
    card(s,'batch','batch_account.main',650,250,'Batch account + pool',('batch_pool.main',))
    card(s,'vault','key_vault.main',650,690,'Key Vault')
    card(s,'acr','container_registry.main',1230,250,'Container Registry')
    card(s,'storage','storage_account.main',1230,690,'Storage account')
    direct(s,b,'batch','id','batch_pool.main','identity_ids','user_assigned_identity.batch_pool','Batch pool uses this managed identity','identity')
    role(s,b,'id','acr','role_assignment.batch_pool_acr','user_assigned_identity.batch_pool','container_registry.main','Pool identity: AcrPull')
    role(s,b,'id','storage','role_assignment.batch_pool_storage','user_assigned_identity.batch_pool','storage_account.main','Pool identity storage role; inspect declared role on identity sheet')
    wire(s,b,'id','vault','Pool identity Key Vault access policy', [('key_vault_access_policy.batch_pool','object_id','user_assigned_identity.batch_pool'),('key_vault_access_policy.batch_pool','key_vault_id','key_vault.main')],'identity')
    note(s,'Evidence limit','Identity grants are distinct from successful registry pulls or storage operations. Credentials and start-task command bodies are excluded; field omissions remain listed.')
    return [first,s.finish()]

def private_hub(f,b):
    s=scene('overview','Private endpoints: hub placement and PaaS bindings',f)
    box(s,'hub','virtual_network.hub',(45,170,1000,750),'Hub virtual network')
    box(s,'pe','subnet.private_endpoints',(85,310,900,370),'Private endpoint subnet',parent='hub')
    card(s,'blobpe','private_endpoint.storage_blob',145,480,'Blob private endpoint',parent='pe')
    card(s,'kvpe','private_endpoint.key_vault',655,480,'Vault private endpoint',parent='pe')
    card(s,'storage','storage_account.main',1210,310,'Storage account')
    card(s,'vault','key_vault.main',1210,720,'Key Vault')
    card(s,'nsg','network_security_group.pe',410,760,'Endpoint subnet NSG')
    direct(s,b,'blobpe','storage','private_endpoint.storage_blob','private_connection_resource_id','storage_account.main','Blob private_service_connection target is this storage account')
    direct(s,b,'kvpe','vault','private_endpoint.key_vault','private_connection_resource_id','key_vault.main','Vault private_service_connection target is this Key Vault')
    wire(s,b,'pe','nsg','Private endpoint subnet has an explicit NSG association',[('subnet_network_security_group_association.pe','subnet_id','subnet.private_endpoints'),('subnet_network_security_group_association.pe','network_security_group_id','network_security_group.pe')],'control')
    note(s,'External spokes','The source accepts external spoke IDs and names. No spoke resource instances, reciprocal peerings or on-premises networks are invented.')
    first=s.finish();s=scene('engineering','Private DNS: resolver, endpoint subnets and zone links',f)
    box(s,'hub','virtual_network.hub',(45,175,1020,730),'Hub virtual network')
    box(s,'in','subnet.dns_inbound',(85,325,410,250),'Inbound resolver subnet',parent='hub')
    box(s,'out','subnet.dns_outbound',(600,325,410,250),'Outbound resolver subnet',parent='hub')
    card(s,'resolver','private_dns_resolver.main',440,720,'DNS Private Resolver',('private_dns_resolver_inbound_endpoint.main','private_dns_resolver_outbound_endpoint.main'),parent='hub')
    card(s,'zones','private_dns_zone.zones',1210,330,'Private DNS zones')
    card(s,'pe','private_endpoint.storage_blob',1210,720,'Blob private endpoint')
    for endpoint,target,subnet in [('inbound','in','dns_inbound'),('outbound','out','dns_outbound')]:
        wire(s,b,'resolver',target,endpoint.title()+' endpoint template references this subnet',[('private_dns_resolver_'+endpoint+'_endpoint.main','private_dns_resolver_id','private_dns_resolver.main'),('private_dns_resolver_'+endpoint+'_endpoint.main','subnet_id','subnet.'+subnet)],'control')
    wire(s,b,'zones','hub','Zone-link family iterates private zones and binds the hub VNet',[('private_dns_zone_virtual_network_link.hub','for_each','private_dns_zone.zones'),('private_dns_zone_virtual_network_link.hub','virtual_network_id','virtual_network.hub')],'control')
    direct(s,b,'pe','zones','private_endpoint.storage_blob','private_dns_zone_ids','private_dns_zone.zones','Blob endpoint private DNS zone-group reference','control')
    note(s,'DNS scope','Inbound/outbound endpoint settings are on the DNS endpoint sheet. No DNS forwarding ruleset is declared. These bindings do not prove name resolution from any client.')
    return [first,s.finish()]

def desktop(f,b):
    s=scene('overview','Virtual Desktop: control-plane bindings and VM placement',f)
    card(s,'workspace','virtual_desktop_workspace.main',90,220,'AVD workspace')
    card(s,'group','virtual_desktop_application_group.main',670,220,'Desktop application group')
    card(s,'pool','virtual_desktop_host_pool.main',1230,220,'Host pool',('virtual_desktop_host_pool_registration_info.main',))
    box(s,'vnet','virtual_network.main',(45,440,940,480),'Session-host virtual network')
    box(s,'subnet','subnet.session_hosts',(90,560,840,300),'Session-host subnet',parent='vnet')
    card(s,'vms','windows_virtual_machine.session_hosts',390,700,'Windows VM family',('network_interface.session_hosts',),parent='subnet')
    card(s,'storage','storage_account.main',1230,680,'Profile storage',('storage_share.profiles',))
    wire(s,b,'workspace','group','Workspace/application-group association',[('virtual_desktop_workspace_application_group_association.main','workspace_id','virtual_desktop_workspace.main'),('virtual_desktop_workspace_application_group_association.main','application_group_id','virtual_desktop_application_group.main')],'control')
    direct(s,b,'group','pool','virtual_desktop_application_group.main','host_pool_id','virtual_desktop_host_pool.main','Application group host_pool_id reference','control')
    note(s,'Enrollment and profile gaps','The selected Terraform has no VM-to-host-pool registration extension, domain-join extension or FSLogix mount configuration. VM placement is supported by NIC/subnet references; a functioning desktop session is not established.')
    first=s.finish();s=scene('engineering','Virtual Desktop: VM identity, profiles and subnet controls',f)
    card(s,'vms','windows_virtual_machine.session_hosts',80,250,'Windows session-host family')
    card(s,'id','user_assigned_identity.main',650,460,'Managed identity')
    card(s,'storage','storage_account.main',1220,250,'Profile storage',('storage_share.profiles',))
    card(s,'vault','key_vault.main',1220,690,'Key Vault')
    box(s,'subnet','subnet.session_hosts',(45,655,410,240),'Session-host subnet')
    card(s,'nsg','network_security_group.session_hosts',650,760,'Session-host NSG')
    direct(s,b,'vms','id','windows_virtual_machine.session_hosts','identity_ids','user_assigned_identity.main','VM family identity_ids reference','identity')
    role(s,b,'id','storage','role_assignment.identity_storage','user_assigned_identity.main','storage_account.main','Managed identity storage-role assignment; not an FSLogix mount')
    role(s,b,'id','vault','role_assignment.identity_kv','user_assigned_identity.main','key_vault.main','Managed identity Key Vault-role assignment')
    wire(s,b,'subnet','nsg','Session subnet NSG association',[('subnet_network_security_group_association.session_hosts','subnet_id','subnet.session_hosts'),('subnet_network_security_group_association.session_hosts','network_security_group_id','network_security_group.session_hosts')],'control')
    note(s,'Source conflict','Two declarations use azurerm_log_analytics_workspace.main. Neither is selected as the winner; diagnostics and all conflicting declarations remain in the coverage ledger.')
    return [first,s.finish()]

def arc(f,b):
    s=scene('overview','Azure Arc: Kubernetes configuration and management services',f)
    zone(s,'clusterzone',(45,185,710,590),'Arc Kubernetes declaration family')
    card(s,'clusters','arc_kubernetes_cluster.clusters',260,390,'Arc Kubernetes clusters',('arc_kubernetes_cluster_extension.container_insights','arc_kubernetes_flux_configuration.gitops'))
    card(s,'logs','log_analytics_workspace.main',1190,300,'Log Analytics')
    card(s,'auto','automation_account.main',1190,700,'Automation account')
    wire(s,b,'clusters','logs','Container Insights extension references the cluster family and Log Analytics',[('arc_kubernetes_cluster_extension.container_insights','cluster_id','arc_kubernetes_cluster.clusters'),('arc_kubernetes_cluster_extension.container_insights','configuration_settings','log_analytics_workspace.main')],'dependency')
    wire(s,b,'auto','logs','Log Analytics linked service references the automation account',[('log_analytics_linked_service.automation','workspace_id','log_analytics_workspace.main'),('log_analytics_linked_service.automation','read_access_id','automation_account.main')],'control')
    note(s,'GitOps and machine scope','Flux settings, source branch/path and sync intervals are documented on their own sheet. Machine extensions accept external machine IDs; no Arc machine resource or discovered Kubernetes workload is invented.')
    first=s.finish();s=scene('engineering','Azure Arc: onboarding identity and governance definitions',f)
    card(s,'id','user_assigned_identity.arc_onboarding',90,460,'Arc onboarding identity')
    card(s,'vault','key_vault.main',650,250,'Key Vault')
    card(s,'logs','log_analytics_workspace.main',650,690,'Log Analytics')
    card(s,'policy','policy_definition.require_mma',1220,450,'Agent policy definition',('resource_group_policy_assignment.require_mma',))
    role(s,b,'id','vault','role_assignment.kv_arc_secrets_user','user_assigned_identity.arc_onboarding','key_vault.main','Onboarding identity Key Vault Secrets User')
    role(s,b,'id','logs','role_assignment.arc_law_contributor','user_assigned_identity.arc_onboarding','log_analytics_workspace.main','Onboarding identity Log Analytics Contributor')
    note(s,'Governance is declared intent','A policy definition/assignment does not establish remediation or compliance. The policy JSON body and protected extension settings are omitted from the safe projection. A repeated count attribute remains a source error.')
    return [first,s.finish()]

def identity_map(f,b,title,principal,roles):
    s=scene('engineering',title,f);card(s,'id',principal,90,465,'Managed identity')
    positions=[(650,250),(1220,250),(650,690),(1220,690)]
    for i,(scope,label,owner) in enumerate(roles):
        key='target'+str(i);icon='azure-openai' if scope.startswith('cognitive_account.') else None
        card(s,key,scope,*positions[i],label,icon=icon)
        role(s,b,'id',key,owner,principal,scope,'Identity role '+owner.split('.')[-1]+' on '+label)
    note(s,'Access scope','Exact role names and conditions are on the identity sheets. A role assignment does not prove effective permissions, a running agent, retrieval quality or successful data access.')
    return s.finish()

def rag(f,b):
    s=scene('overview','RAG: Function app, model deployments and search bindings',f)
    card(s,'func','linux_function_app.rag',90,440,'Conditional RAG Function app')
    card(s,'ai','cognitive_account.openai',650,250,'Azure OpenAI',('cognitive_deployment.models',),icon='azure-openai')
    card(s,'search','search_service.main',650,690,'Azure AI Search')
    card(s,'storage','storage_account.main',1220,440,'Documents and chunks',('storage_container.documents','storage_container.chunks'))
    direct(s,b,'func','ai','linux_function_app.rag','app_settings','cognitive_account.openai','Function app-setting reference to OpenAI; model declarations remain symbolic')
    direct(s,b,'func','search','linux_function_app.rag','app_settings','search_service.main','Function app-setting reference to Search; no query execution asserted')
    direct(s,b,'func','storage','linux_function_app.rag','storage_account_name','storage_account.main','Function host storage-account binding; ingestion is not established')
    note(s,'RAG implementation gap','There is no declared Search index, indexer, vector schema, embedding pipeline or running retrieval workload in the selected Terraform. Containers and endpoint references are infrastructure inputs.')
    return [s.finish(),identity_map(f,b,'RAG: shared identity and service-role assignments','user_assigned_identity.main',[
        ('cognitive_account.openai','Azure OpenAI','role_assignment.identity_openai'),('search_service.main','Azure AI Search','role_assignment.identity_search_index'),('storage_account.main','Blob storage','role_assignment.identity_storage_blob'),('key_vault.main','Key Vault','role_assignment.identity_kv_secrets')])]

def containers(f,b):
    s=scene('overview','Container Apps: environment networking and service dependencies',f)
    box(s,'vnet','virtual_network.main',(45,175,910,740),'Application virtual network')
    box(s,'subnet','subnet.cae',(90,320,815,480),'Delegated environment subnet',parent='vnet')
    card(s,'environment','container_app_environment.main',170,530,'Container Apps environment',parent='subnet')
    card(s,'apps','container_app.apps',600,530,'Container App family',parent='subnet')
    card(s,'acr','container_registry.main',1200,310,'Container Registry')
    card(s,'bus','servicebus_namespace.main',1200,710,'Service Bus',('servicebus_queue.orders','servicebus_queue.notifications'))
    direct(s,b,'apps','environment','container_app.apps','container_app_environment_id','container_app_environment.main','Container App family references its environment; for_each remains symbolic','control')
    note(s,'App family detail','The environment includes a for_each Container App family. The runtime sheet shows image, CPU, memory, replicas and ingress conditions. Registry and messaging grants are shown separately; no application traffic is inferred.')
    note(s,'Source conflict','Duplicate Log Analytics declarations prevent choosing a monitoring workspace. The Container Apps environment retains that unresolved reference in its configuration sheet.')
    first=s.finish()
    s=scene('engineering','Container Apps: app identity binding and dependency grants',f)
    card(s,'apps','container_app.apps',90,230,'Container App family')
    card(s,'id','user_assigned_identity.main',90,465,'Managed identity')
    for key,scope,label,owner,x,y in [
        ('acr','container_registry.main','Container Registry','role_assignment.identity_acr_pull',650,250),
        ('bus','servicebus_namespace.main','Service Bus','role_assignment.identity_sb_sender',1220,250),
        ('vault','key_vault.main','Key Vault','role_assignment.identity_kv_secrets',650,690)]:
        card(s,key,scope,x,y,label)
        role(s,b,'id',key,owner,'user_assigned_identity.main',scope,'Identity role '+owner.split('.')[-1]+' on '+label)
    direct(s,b,'apps','id','container_app.apps','identity_ids','user_assigned_identity.main','Container App family assigns this user-managed identity; effective access is unverified','identity')
    note(s,'Access scope','Exact role names and conditions are on the identity sheets. A role assignment does not prove registry authentication, effective permissions or successful messaging operations.')
    return [first,s.finish()]

def nat(f,b):
    s=scene('overview','NAT egress: address associations and unresolved subnet attachment',f)
    box(s,'vnet','virtual_network.main',(45,175,900,740),'Declared virtual network')
    box(s,'workload','subnet.workload',(90,315,370,470),'Workload subnet',parent='vnet')
    box(s,'bastionnet','subnet.bastion',(510,315,380,470),'Bastion subnet',parent='vnet')
    card(s,'bastion','bastion_host.main',585,555,'Azure Bastion',parent='bastionnet')
    card(s,'nat','nat_gateway.main',1170,190,'NAT Gateway')
    card(s,'ip','public_ip.nat',1010,460,'NAT public IP')
    card(s,'prefix','public_ip_prefix.nat',1330,680,'NAT public IP prefix')
    wire(s,b,'nat','ip','NAT public-IP association',[('nat_gateway_public_ip_association.main','nat_gateway_id','nat_gateway.main'),('nat_gateway_public_ip_association.main','public_ip_address_id','public_ip.nat')],'control')
    wire(s,b,'nat','prefix','NAT public-IP-prefix association',[('nat_gateway_public_ip_prefix_association.main','nat_gateway_id','nat_gateway.main'),('nat_gateway_public_ip_prefix_association.main','public_ip_prefix_id','public_ip_prefix.nat')],'control')
    note(s,'Broken source attachment','The NAT association targets azurerm_subnet.main, which is not declared. The NSG association also targets undeclared .main resources. No NAT-to-workload or NSG-to-workload connection is drawn.')
    first=s.finish();s=scene('engineering','NAT example: Bastion and flow-log configuration',f)
    card(s,'bastion','bastion_host.main',90,270,'Azure Bastion')
    card(s,'public','public_ip.bastion',650,270,'Bastion public IP')
    card(s,'watcher','network_watcher.main',90,690,'Network Watcher',('network_watcher_flow_log.workload',))
    card(s,'storage','storage_account.flow_logs',650,690,'Flow-log storage')
    card(s,'logs','log_analytics_workspace.main',1230,690,'Log Analytics')
    card(s,'nsg','network_security_group.workload',1230,270,'Declared workload NSG')
    direct(s,b,'bastion','public','bastion_host.main','public_ip_address_id','public_ip.bastion','Bastion IP configuration public-IP reference','control')
    wire(s,b,'watcher','storage','Flow-log definition references Network Watcher and storage',[('network_watcher_flow_log.workload','network_watcher_name','network_watcher.main'),('network_watcher_flow_log.workload','storage_account_id','storage_account.flow_logs')],'dependency')
    direct(s,b,'watcher','logs','network_watcher_flow_log.workload','workspace_resource_id','log_analytics_workspace.main','Traffic analytics workspace reference; flow-log NSG target is unresolved','dependency')
    note(s,'No repair implied','The flow-log resource references azurerm_network_security_group.main rather than the declared .workload. NSG rule definitions remain documented, without claiming association, effective filtering or successful logging.')
    return [first,s.finish()]

def agent(f,b):
    s=scene('overview','Agent baseline: two ML workspaces and shared dependencies',f)
    card(s,'hub','machine_learning_workspace.hub',90,270,'ML workspace: hub label')
    card(s,'project','machine_learning_workspace.project',90,690,'ML workspace: project label')
    card(s,'storage','storage_account.main',680,270,'Shared workspace storage',('storage_container.agent_artifacts',))
    card(s,'vault','key_vault.main',680,690,'Shared Key Vault')
    card(s,'ai','cognitive_account.openai',1230,270,'Azure OpenAI',('cognitive_deployment.models',),icon='azure-openai')
    card(s,'search','search_service.main',1230,690,'Azure AI Search')
    for key,owner in [('hub','machine_learning_workspace.hub'),('project','machine_learning_workspace.project')]:
        direct(s,b,key,'storage',owner,'storage_account_id','storage_account.main',key.title()+'-labeled workspace storage reference')
        direct(s,b,key,'vault',owner,'key_vault_id','key_vault.main',key.title()+'-labeled workspace Key Vault reference')
    note(s,'Foundry naming is not a resource relationship','Both resources are azurerm_machine_learning_workspace with no Hub/Project kind or hub-to-project association in these blocks. No Foundry agent, tool connection, conversation store or runtime workflow is declared.')
    return [s.finish(),identity_map(f,b,'Agent baseline: shared identity and AI service roles','user_assigned_identity.main',[
        ('cognitive_account.openai','Azure OpenAI','role_assignment.identity_openai'),('search_service.main','Azure AI Search','role_assignment.identity_search_index'),('storage_account.main','Artifact storage','role_assignment.identity_storage_blob'),('key_vault.main','Key Vault','role_assignment.identity_kv_secrets')])]

def serverless(f,b):
    s=scene('overview','Serverless API: gateway backend and Function dependencies',f)
    card(s,'apim','api_management.main',90,460,'API Management',('api_management_api.main','api_management_backend.main','api_management_api_policy.main'))
    card(s,'func','linux_function_app.main',650,460,'Function app')
    card(s,'cosmos','cosmosdb_account.main',1210,250,'Conditional Cosmos DB',('cosmosdb_sql_database.main','cosmosdb_sql_container.main'))
    card(s,'storage','storage_account.main',1210,690,'Function host storage')
    wire(s,b,'apim','func','APIM API service_url references the Function hostname',[('api_management_api.main','api_management_name','api_management.main'),('api_management_api.main','service_url','linux_function_app.main')])
    direct(s,b,'func','cosmos','linux_function_app.main','app_settings','cosmosdb_account.main','Function app-setting reference to Cosmos DB; credential values excluded')
    direct(s,b,'func','storage','linux_function_app.main','storage_account_name','storage_account.main','Function storage-account-name binding')
    note(s,'Configured backend, not a tested API','The code provides an APIM backend/API URL. Deployment of function code, route behavior, API authentication and Cosmos queries were not executed. APIM XML policy content remains in the omission ledger.')
    first=s.finish();s=scene('engineering','Serverless API: hosting, Key Vault policy and telemetry',f)
    card(s,'func','linux_function_app.main',90,460,'Function app identity')
    card(s,'plan','service_plan.main',650,250,'Function hosting plan')
    card(s,'vault','key_vault.main',650,690,'Key Vault')
    card(s,'apim','api_management.main',1210,250,'API Management')
    card(s,'insights','application_insights.main',1210,690,'Application Insights')
    direct(s,b,'func','plan','linux_function_app.main','service_plan_id','service_plan.main','Function service_plan_id reference','control')
    wire(s,b,'func','vault','Function identity Key Vault access policy',[('key_vault_access_policy.function_app','object_id','linux_function_app.main'),('key_vault_access_policy.function_app','key_vault_id','key_vault.main')],'identity')
    wire(s,b,'apim','insights','APIM logger references Application Insights',[('api_management_logger.main','api_management_name','api_management.main'),('api_management_logger.main','resource_id','application_insights.main')],'dependency')
    direct(s,b,'func','insights','linux_function_app.main','application_insights_key','application_insights.main','Function telemetry binding; instrumentation key value excluded','dependency')
    note(s,'Companion sheets','Review Cosmos partition keys/indexing, Function runtime and CORS, APIM API subscription setting, budgets, diagnostics and Key Vault permissions on their source-linked sheets.')
    return [first,s.finish()]

BUILDERS={'devops-delivery-platform':devops,'batch-compute-platform':batch,'private-endpoint-hub':private_hub,'virtual-desktop-platform':desktop,'arc-hybrid-platform':arc,'foundry-rag-platform':rag,'container-apps-platform':containers,'nat-egress-platform':nat,'foundry-agent-platform':agent,'serverless-api-platform':serverless}
def build(case_id,facts,blocks):return BUILDERS[case_id](facts,blocks)
