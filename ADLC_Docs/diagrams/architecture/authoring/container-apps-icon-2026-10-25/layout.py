"""Team maps and paginated configuration sheets with source-bound text."""
import math
import re
import textwrap
import source

BLUE='#0078b8';INK='#17324b';MUTED='#51697b';LINE='#cbdce8'
DOMAINS=['network','compute','application','data','messaging','identity','operations','supporting']
TITLES={'network':'Network, security rules and routing','compute':'Compute, pools and platform configuration','application':'Applications, AI and API configuration','data':'Databases, storage and data configuration','messaging':'Messaging, streams and event bindings','identity':'Identities and access configuration','operations':'Monitoring and operational configuration','supporting':'Supporting declarations'}

def domain(address):
    name=source.short(address)
    if re.match(r'(virtual_network|subnet|network_|nat_|firewall|route_|public_ip|private_|bastion|local_network|lb\b|lb_)',name):return 'network'
    if re.match(r'(kubernetes|linux_virtual|windows_virtual|batch|virtual_desktop|managed_disk|proximity|availability)',name):return 'compute'
    if re.match(r'(cosmos|redis|storage|mssql|postgresql|synapse|netapp)',name):return 'data'
    if re.match(r'(event|servicebus|iothub|stream_analytics|web_pubsub)',name):return 'messaging'
    if re.match(r'(key_vault|user_assigned|role_assignment)',name):return 'identity'
    if re.match(r'(log_analytics|monitor|application_insights|automation|arc_|policy_|resource_group_policy)',name):return 'operations'
    if name=='supporting':return 'supporting'
    return 'application'

def icon_for(row,mapping):
    typ=row['resourceType']
    if typ in mapping:return typ
    if typ=='azurerm_cognitive_account':
        kind=source.reader.value_text(row['values'].get('kind'))
        if kind=='OpenAI':return 'azure-openai'
        if kind=='ContentSafety':return 'content-safety'
    return None

def wrap(value,width,size=16):
    return textwrap.wrap(str(value),width=max(12,int(width/(size*.54))),break_long_words=True,break_on_hyphens=False) or ['']

def page(key,title,kind,domain_name,width=1680,height=1500):
    return {'id':key,'title':title,'kind':kind,'domain':domain_name,'width':width,'height':height,'items':[],'resources':[],'settings':[],'sourceEdges':[]}

def add(p,kind,**args):
    item={'id':'i'+str(len(p['items'])),'kind':kind,**args};p['items'].append(item);return item

def box(p,x,y,w,h,fill='#fff',stroke=LINE,**kwargs):return add(p,'rect',x=x,y=y,w=w,h=h,fill=fill,stroke=stroke,**kwargs)
def text(p,x,y,value,size=16,color=INK,bold=False,**kwargs):return add(p,'text',x=x,y=y,text=str(value),size=size,color=color,bold=bold,**kwargs)
def lines(p,x,y,value,width,size=16,leading=21,**kwargs):
    values=wrap(value,width,size)
    for i,value in enumerate(values):text(p,x,y+i*leading,value,size,**kwargs)
    return len(values)*leading

def heading(p,subtitle):
    box(p,0,0,p['width'],118,fill='#102c46',stroke='#102c46')
    text(p,36,34,'AZURE / TEAM SOURCE DOCUMENTATION',12,color='#a9dfff')
    text(p,36,72,p['title'],26,color='#fff',bold=True)
    text(p,36,101,subtitle,14,color='#cce5f4')
    text(p,36,p['height']-24,'Declared IaC | [INPUT DEFAULT] is a default, not a deployment value | expressions are not evaluated | click a setting for source',12,color=MUTED)

def setting_key(s):return s['resource']+'|'+s['block']+'|'+s['field']+'|'+str(s['source']['line'])

def label(s):
    path=s['block'].removeprefix('resource').strip('/')
    return (path+' / ' if path else '')+s['field']

def topology(scene,facts,detail_links):
    p=page('map-'+scene['id'],scene['title'],'topology','topology',scene['width']*2,scene['height']*2+len(scene['edges'])*46+100)
    rows={r['address']:r for r in facts['resources']}
    heading(p,'Configured relationships and placement | '+facts['status'].replace('-',' ').upper()+' | Open a service sheet for full configuration')
    for item in scene['items']:
        if item['kind']=='symbol':continue
        x,y,w,h=[v*2 for v in item['rect']]
        box(p,x,y,w,h,fill='#f4f9fd' if item['kind']=='boundary' else '#fafcfe',stroke=BLUE if item['kind']=='boundary' else LINE,ref=item['refs'],bindingKind=item['kind'],sceneId=item['id'])
        text(p,x+24,y+34,item['label'],21,bold=True,color=BLUE)
        if item['icon']:add(p,'icon',x=x+w-50,y=y+14,w=30,h=30,icon=item['icon'],ref=item['refs'])
        if item['refs']:
            ref=item['refs'][0];p['resources']+=item['refs']
            text(p,x+24,y+60,source.short(ref),13,color=MUTED,href='index.html#'+detail_links.get(ref,'catalog'))
            found=[s for s in source.highlights(facts,ref) if s['field'] in {'address_prefixes','address_space','name'}]
            yy=y+85
            for s in found[:2]:
                value=s['field']+' = '+s['text'];chunk=wrap(value,w-48,14)
                if len(chunk)>3:continue
                yy+=lines(p,x+24,yy,value,w-48,14,18,source=s['source'],setting=setting_key(s),color=MUTED)
                p['settings'].append(setting_key(s))
    for edge in scene['edges']:
        color=source.compose.COLORS[edge['tone']]
        add(p,'edge',points=[[x*2,y*2] for x,y in edge['points']],color=color,dashed=edge['tone'] in {'identity','dependency'},label=edge['label'],proofs=edge['evidence'],fromKey=edge['from'],toKey=edge['to'])
        bx,by=[v*2 for v in edge['badge']]
        box(p,bx-16,by-16,32,32,fill='#fff',stroke=color)
        text(p,bx-6,by+5,str(scene['edges'].index(edge)+1),15,color=color)
        p['sourceEdges'].append(edge)
    for item in scene['items']:
        if item['kind']!='symbol':continue
        x,y,w,h=[v*2 for v in item['rect']];ref=item['refs'][0]
        p['resources']+=item['refs']
        box(p,x,y,w,h,fill='#fff',stroke=LINE,ref=item['refs'],bindingKind='service',href='index.html#'+detail_links.get(ref,'catalog'),sceneId=item['id'])
        add(p,'icon',x=x+12,y=y+12,w=38,h=38,icon=item['icon'],ref=[ref])
        title=wrap(item['label'],w-76,17)
        for i,t in enumerate(title[:2]):text(p,x+62,y+28+20*i,t,17,bold=True)
        text(p,x+12,y+68,source.short(ref),12,color=MUTED,href='index.html#'+detail_links.get(ref,'catalog'))
        yy=y+94;shown=0
        children=[source.short(a) for a in item['refs'][1:]]
        maxfacts=3 if children else 5
        for s in source.highlights(facts,ref,20):
            value_text=s['text']
            if s['value']['state']=='expression' and len(s['value'].get('references',[]))==1:
                var=s['value']['references'][0]
                default=next((d['default'] for d in facts['defaults'] if 'var.'+d['name']==var),None)
                if default and default['state']=='literal' and s['value'].get('display')==var:value_text=source.reader.value_text(default)+' [input default]'
            value=s['field']+' = '+value_text
            chunk=wrap(value,w-24,17)
            reserve=49 if children else 25
            if len(chunk)>3 or yy+20*len(chunk)>y+h-reserve:continue
            yy+=lines(p,x+12,yy,value,w-24,17,20,source=s['source'],setting=setting_key(s));shown+=1;p['settings'].append(setting_key(s))
            if shown>=maxfacts:break
        if children:
            value='Includes: '+', '.join(children)
            chunk=wrap(value,w-24,14)
            if len(chunk)<=2:lines(p,x+12,y+h-48,value,w-24,14,17,color=BLUE)
            else:text(p,x+12,y+h-31,str(len(children))+' child declarations on detail sheets',14,color=BLUE)
        if not shown:
            lines(p,x+12,yy,item['detail'],w-24,14,18,color=MUTED)
        text(p,x+12,y+h-9,'Open source configuration →',12,color=BLUE,href='index.html#'+detail_links.get(ref,'catalog'))
    y=scene['height']*2-10
    for note in scene.get('notes',[]):
        text(p,40,y,note['title'],16,bold=True,color='#94601a');y+=25
        y+=lines(p,40,y,note['body'],p['width']-80,16,22,color=MUTED)+24
    text(p,40,y,'CONFIGURED RELATIONSHIPS — numbered lines show source bindings, not proven traffic',16,bold=True)
    y+=34
    for i,e in enumerate(scene['edges']):
        y+=lines(p,40,y,str(i+1)+'. '+e['label'],p['width']-80,16,22)
    p['height']=max(p['height'],y+75)
    # Footer is moved if the relationship key increased page height.
    for it in p['items']:
        if it['kind']=='text' and it['text'].startswith('Declared IaC |'):it['y']=p['height']-24
    p['resources']=sorted(set(p['resources']))
    return p

def detail_pages(facts,mapping):
    rows={r['address']:r for r in facts['resources']};groups=source.family_groups(facts,mapping)
    outputs=[];links={};settings_by={a:source.settings_for(facts,a) for a in rows}
    for domain_name in DOMAINS:
        groups_here=[(anchor,members) for anchor,members in groups.items() if domain(anchor)==domain_name]
        if not groups_here:continue
        number=0;p=None;column=0;cursor=0
        def new_page():
            nonlocal p,number,column,cursor
            number+=1;p=page(domain_name+'-'+str(number).zfill(2),TITLES[domain_name]+' / '+str(number),'configuration',domain_name)
            heading(p,'Exact safe settings and resource-reference bindings | '+facts['status'].replace('-',' ').upper()+' | resource families are not expanded')
            outputs.append(p);column=0;cursor=160
        def ensure(height):
            nonlocal column,cursor
            if p is None:new_page()
            if cursor+height>1420:
                if column==0:column=1;cursor=160
                else:new_page()
        def xpos():return 36+column*824
        def continued(height,address):
            nonlocal cursor
            before=(p['id'],column)
            ensure(height+75)
            if (p['id'],column)!=before:
                x=xpos()
                box(p,x,cursor,788,58,fill='#e9f3fa',stroke=LINE,ref=[address],bindingKind='configuration-continuation')
                lines(p,x+12,cursor+23,source.short(address)+' / continued',760,14,19,bold=True)
                cursor+=72
        for anchor,members in groups_here:
            order=([anchor] if anchor in members else [])+[a for a in members if a!=anchor]
            for address in order:
                resource=rows[address];allsettings=settings_by[address]
                ensure(130);x=xpos();links.setdefault(address,p['id']);p['resources'].append(address)
                icon=icon_for(resource,mapping)
                box(p,x,cursor,788,68,fill='#e9f3fa',stroke=LINE,ref=[address],bindingKind='configuration-table-heading')
                offset=16
                if icon:add(p,'icon',x=x+12,y=cursor+12,w=34,h=34,icon=icon,ref=[address]);offset=58
                display_name=({'azurerm_synapse_spark_pool':'Spark pool / ','azurerm_container_app':'Container App family / '}.get(resource['resourceType'],''))+source.short(address)
                title=wrap(display_name,760-offset,16)
                for i,t in enumerate(title):text(p,x+offset,cursor+24+i*18,t,16,bold=True,source=resource['source'])
                text(p,x+offset,cursor+59,resource['source']['path'].split('/')[-1]+':'+str(resource['source']['line']),12,color=MUTED,source=resource['source'])
                cursor+=80
                # A table row records the exact resource reference, without asserting containment or traffic.
                references=[e for e in facts['relationships'] if e['from']==address and e['field'] not in {'resource_group_name','location','depends_on'}]
                if references:
                    refs=sorted({source.short(e['to'])+' ['+e['field']+']' for e in references})
                    value='References → '+'; '.join(refs)
                    for chunk in textwrap.wrap(value,90,break_long_words=True):
                        continued(27,address);x=xpos();text(p,x+12,cursor+16,chunk,14,color=BLUE,ref=[address]);cursor+=25;p['resources'].append(address)
                    cursor+=7
                for s in allsettings:
                    lab=label(s);lablines=wrap(lab,760,12)
                    value=wrap(s['text'],760,16)
                    # Split exceptionally long arrays/default objects into continued rows, never truncate values.
                    for part in range(0,len(value),36):
                        chunk=value[part:part+36];height=20*len(chunk)+16*len(lablines)+15
                        continued(height+8,address);x=xpos();p['resources'].append(address)
                        box(p,x,cursor,788,height,fill='#fff',stroke='#edf2f6',setting=setting_key(s),ref=[address])
                        yy=cursor+15
                        for l in lablines:text(p,x+12,yy,l+(' (continued)' if part else ''),12,color=MUTED,source=s['source']);yy+=16
                        for l in chunk:text(p,x+12,yy,l,16,source=s['source'],setting=setting_key(s));yy+=20
                        p['settings'].append(setting_key(s));cursor+=height+5
                if not allsettings:
                    ensure(50);x=xpos();text(p,x+12,cursor+20,'No safe allowlisted settings; see the projection ledger.',14,color=MUTED);cursor+=50
                cursor+=24
        for p0 in [o for o in outputs if o['domain']==domain_name]:p0['resources']=sorted(set(p0['resources']))
    return outputs,links

def matrices(facts):
    aliases={
        'source_address_prefix':('source_address_prefix','source_address_prefixes','source_application_security_group_ids'),
        'destination_address_prefix':('destination_address_prefix','destination_address_prefixes','destination_application_security_group_ids'),
        'source_port_range':('source_port_range','source_port_ranges'),
        'destination_port_range':('destination_port_range','destination_port_ranges'),
        'partition_key_path':('partition_key_path','partition_key_paths'),
        'enable_auto_scaling':('enable_auto_scaling','auto_scaling_enabled'),
    }
    captions={'source_address_prefix':'Source addresses / ASGs','destination_address_prefix':'Destination addresses / ASGs','source_port_range':'Source ports','destination_port_range':'Destination ports','partition_key_path':'Partition key path(s)','enable_auto_scaling':'Autoscaling'}
    specs=[
        ('rules','NSG rules',lambda a,b:a.startswith('azurerm_network_security_rule.') and b=='resource' or '/security_rule[' in b and b.count('/')==1,['name','priority','direction','access','protocol','source_address_prefix','destination_address_prefix','source_port_range','destination_port_range']),
        ('firewall-rules','Firewall policy rules',lambda a,b:a.startswith('azurerm_firewall_policy_rule_collection_group.') and re.search(r'/rule\[[^/]+\]$',b),['name','action','priority','source_addresses','destination_addresses','destination_fqdns','destination_ports','protocols']),
        ('routes','Route definitions',lambda a,b:a.startswith('azurerm_route_table.') and '/route[' in b and b.count('/')==1,['name','address_prefix','next_hop_type','next_hop_in_ip_address']),
        ('node-pools','AKS node pools',lambda a,b:a.startswith('azurerm_kubernetes_cluster_node_pool.') and b=='resource' or a.startswith('azurerm_kubernetes_cluster.') and '/default_node_pool[' in b and b.count('/')==1,['name','vm_size','node_count','enable_auto_scaling','min_count','max_count','vnet_subnet_id','pod_subnet_id']),
        ('data-entities','Data entities and retention',lambda a,b:b=='resource' and a.startswith(('azurerm_cosmosdb_sql_container.','azurerm_storage_container.','azurerm_storage_data_lake_gen2_filesystem.','azurerm_postgresql_flexible_server_database.','azurerm_mssql_database.','azurerm_storage_share.')),['name','database_name','partition_key_path','default_ttl','throughput','max_throughput','container_access_type','quota']),
        ('message-entities','Messaging entities and delivery settings',lambda a,b:b=='resource' and a.startswith(('azurerm_eventhub.','azurerm_servicebus_topic.','azurerm_servicebus_queue.','azurerm_servicebus_subscription.','azurerm_eventgrid_event_subscription.')),['name','namespace_name','partition_count','message_retention','default_message_ttl','max_delivery_count','dead_lettering_on_message_expiration'])
,
        ('batch-pools','Batch pool configuration',lambda a,b:a.startswith('azurerm_batch_pool.') and b=='resource',['vm_size','node_agent_sku_id','target_dedicated_nodes','target_low_priority_nodes','evaluation_interval','resize_timeout','subnet_id']),
        ('desktop-pools','Virtual Desktop host-pool configuration',lambda a,b:a.startswith('azurerm_virtual_desktop_host_pool.') and b=='resource',['name','type','load_balancer_type','maximum_sessions_allowed']),
        ('container-runtime','Container App runtime and ingress',lambda a,b:a.startswith('azurerm_container_app.') and b=='resource',['revision_mode','image','cpu','memory','min_replicas','max_replicas','external_enabled','target_port']),
        ('model-deployments','AI model deployment templates',lambda a,b:a.startswith('azurerm_cognitive_deployment.') and b=='resource',['for_each','format','name','version','type','capacity']),
        ('dns-endpoints','DNS resolver endpoint configuration',lambda a,b:a.startswith(('azurerm_private_dns_resolver_inbound_endpoint.','azurerm_private_dns_resolver_outbound_endpoint.')) and b=='resource',['private_dns_resolver_id','subnet_id','private_ip_allocation_method','private_ip_address']),
        ('gitops-config','Arc GitOps source configuration',lambda a,b:a.startswith('azurerm_arc_kubernetes_flux_configuration.') and b=='resource',['namespace','scope','url','reference_type','reference_value','sync_interval_in_seconds','path'])
    ]
    output=[];settings=facts['settings'];groups={}
    for s in settings:groups.setdefault((s['resource'],s['block']),[]).append(s)
    for key,title,predicate,fields in specs:
        records=[(a,b,ss) for (a,b),ss in groups.items() if predicate(a,b)]
        if not records:continue
        index=0;p=None;y=0;width=2200;col=(width-260)/len(fields)
        def start():
            nonlocal p,y,index
            index+=1;p=page(key+'-'+str(index).zfill(2),title+' / '+str(index),'matrix','technical',width,1500)
            heading(p,'Source definitions for team review | Not declared ≠ disabled | source conditions remain symbolic | '+facts['status'].replace('-',' ').upper())
            output.append(p);y=162
            box(p,30,y-25,width-60,55,fill='#e9f3fa')
            text(p,42,y,'Resource / block',14,bold=True)
            for i,field in enumerate(fields):lines(p,250+i*col,y,captions.get(field,field),col-20,13,16,bold=True)
            y+=42
        start()
        for address,path,own in records:
            related=[s for s in settings if s['resource']==address and (s['block']==path or s['block'].startswith(path+'/'))]
            if key=='firewall-rules':related+=[s for s in settings if s['resource']==address and s['block']==path.rsplit('/',1)[0] and s['field'] in {'action','priority'}]
            values=[];used=[];matches_by_column=[]
            for field in fields:
                matches=[s for s in related if s['field'] in aliases.get(field,(field,))]
                if not matches and field=='protocols':matches=[s for s in related if '/protocols[' in s['block'] and s['field'] in {'type','port'}]
                values.append('; '.join((s['field']+' = ' if len(matches)>1 or s['field']!=field else '')+s['text'] for s in matches) if matches else 'Not declared');used+=matches;matches_by_column.append(matches)
            labels=wrap(source.short(address)+' / '+path.removeprefix('resource/'),190,13)
            chunks=[wrap(v,col-20,14) for v in values]
            height=max(len(labels)*18,max(len(c)*19 for c in chunks))+30
            # Very large rule destination arrays use continued rows, preserving all values.
            for offset in range(0,max([len(labels),*[len(c) for c in chunks]]),54):
                seglabels=labels[offset:offset+54];segments=[c[offset:offset+54] for c in chunks]
                rh=max([len(seglabels)*18,*[len(c)*19 for c in segments]])+30
                if y+rh>1415:start()
                box(p,30,y,width-60,rh,fill='#fff',stroke=LINE,ref=[address],bindingKind='rule-entity-matrix-row')
                for j,l in enumerate(seglabels):text(p,42,y+21+j*18,l,13,bold=True,source=own[0]['source'])
                for i,chunk in enumerate(segments):
                    matches=matches_by_column[i]
                    for j,l in enumerate(chunk):text(p,250+i*col,y+21+j*19,l,14,source=matches[0]['source'] if matches else own[0]['source'])
                p['resources'].append(address);p['settings'] += [setting_key(s) for s in used];y+=rh+8
        for p0 in [o for o in output if o['id'].startswith(key+'-')]:p0['resources']=sorted(set(p0['resources']))
    return output

def build(facts,scenes,mapping):
    details,links=detail_pages(facts,mapping)
    maps=[topology(s,facts,links) for s in scenes]
    return maps+matrices(facts)+details,links
