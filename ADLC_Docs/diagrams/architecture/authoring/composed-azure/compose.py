"""Target-owned, source-bound composition pilot; not a portable Azure service adapter."""
from __future__ import annotations
import argparse
import base64
import copy
import hashlib
import html
import json
import re
import sys
import textwrap
from collections import Counter
from pathlib import Path
from urllib.parse import quote
import xml.etree.ElementTree as ET

HERE = Path(__file__).resolve().parent
TIME = '2026-10-24T18:00:00Z'
COLORS = {'network':'#0078b8','control':'#b96813','policy':'#8661b5','identity':'#58733b','service':'#137e82','dependency':'#778797'}
FIELDS = set('name location resource_group_name count for_each depends_on address_space address_prefixes virtual_network_name subnet_id vnet_subnet_id pod_subnet_id virtual_network_subnet_id kubernetes_cluster_id private_cluster_enabled kubernetes_version vm_size node_count min_count max_count enable_auto_scaling os_disk_size_gb only_critical_addons_enabled zones network_plugin network_plugin_mode network_policy load_balancer_sku outbound_type azure_policy_enabled role_based_access_control_enabled http_application_routing_enabled managed azure_rbac_enabled secret_rotation_enabled secret_rotation_interval type identity_ids log_analytics_workspace_id application_insights_id workspace_id target_resource_id sku sku_name sku_tier admin_enabled public_network_access_enabled public_network_access network_rule_set_enabled account_tier account_replication_type min_tls_version allow_nested_items_to_be_public enable_https_traffic_only storage_account_name storage_account_id container_access_type soft_delete_retention_days purge_protection_enabled enable_rbac_authorization default_action bypass retention_in_days service_plan_id os_type https_only always_on python_version health_check_path vnet_route_all_enabled ftps_state kind capacity format version cognitive_account_id replication_factor replica_count partition_count semantic_search_sku local_authentication_enabled authentication_failure_mode account_name database_name partition_key_path partition_key_paths default_ttl throughput offer_type enable_automatic_failover consistency_level max_interval_in_seconds max_staleness_prefix failover_priority zone_redundant ip_range_filter is_virtual_network_filter_enabled key_vault_id permissions secret_permissions certificate_permissions key_permissions role_definition_name scope principal_id private_connection_resource_id is_manual_connection subresource_names private_dns_zone_ids private_dns_zone_name virtual_network_id registration_enabled service_endpoints actions category category_group enabled metric_name threshold operator aggregation frequency window_size severity gateway_address vpn_type active_active enable_bgp generation virtual_network_gateway_id local_network_gateway_id dh_group ike_encryption ike_integrity ipsec_encryption ipsec_integrity pfs_group sa_datasize sa_lifetime allocation_method public_ip_address_id private_ip_address_allocation'.split())
SAFE_APP_SETTINGS = set('AZURE_OPENAI_API_VERSION AZURE_SEARCH_INDEX_NAME MAX_CONVERSATION_HISTORY MAX_TOKENS TEMPERATURE TOP_P SEARCH_TOP_K SEARCH_SCORE_THRESHOLD'.split())
SECRET = re.compile(r'password|secret|credential|private_key|shared_key|api_key|access_token|connection_string|tenant_id|object_id|client_id',re.I)

def jb(value):
    return (json.dumps(value,indent=2,sort_keys=True,ensure_ascii=False)+'\n').encode()

def digest(value):
    return hashlib.sha256(value).hexdigest()

def boot(toolkit):
    global reader, runtime, engine, architecture
    sys.path.insert(0,str(toolkit/'scripts'))
    import azure_iac as reader
    import azure_iac_render as runtime
    import diagram_tools as engine
    import architecture_views as architecture

def catalog(root, case):
    starter = Path(case['source'])
    directory = starter / 'terraform' if (root / starter / 'terraform').is_dir() else starter
    facts, manifest = reader.extract(root,directory.as_posix(),'terraform')
    baseline=json.loads((HERE/'source-baseline.json').read_text())[case['id']]
    # Older baselines pin the same source files directly under the starter.
    baseline = {(directory / Path(path).name).as_posix() if Path(path).parent == starter else path: sha
                for path, sha in baseline.items()}
    if {p['path']:p['sha256'] for p in manifest['files']}!=baseline:
        raise ValueError('Source changed: review curated labels, selections and references before updating the baseline and publishing a new version')
    _, payloads = reader.select_sources(root,manifest['sourceDirectory'],'terraform')
    parsed=[]
    for path,text in payloads:
        blocks,_=reader.parse_hcl(text,path)
        parsed.extend(blocks)
    sensitive={'var.'+b.labels[0] for b in parsed if b.kind=='variable' and
               (SECRET.search(b.labels[0]) or b.attributes.get('sensitive',reader.Attribute(False,{})).value is True)}
    changed=True
    while changed:
        changed=False
        for b in parsed:
            if b.kind=='locals':
                for name,a in b.attributes.items():
                    if (SECRET.search(name) or sensitive.intersection(a.references)) and 'local.'+name not in sensitive:
                        sensitive.add('local.'+name); changed=True
    def values(block):
        output={}
        for key,a in sorted(block.attributes.items()):
            if key not in FIELDS: continue
            if SECRET.search(key) and key not in {'secret_rotation_enabled','secret_rotation_interval','secret_permissions'}: continue
            if key in {'principal_id','gateway_address'} and not a.expression:
                output[key]={'state':'sensitive','display':'Literal identifier omitted','references':[],'source':a.source}
            else: output[key]=reader.project_value(a,sensitive)
        if 'app_settings' in block.attributes:
            a=block.attributes['app_settings']
            if isinstance(a.value,dict):
                for key,value in a.value.items():
                    if key in SAFE_APP_SETTINGS:
                        output['app_settings.'+key]=reader.project_value(reader.Attribute(value,a.source,[],reader.has_expression(value)),sensitive)
        return output
    def detail(block,owner,index):
        return {'id':reader.stable_id('detail',case['source'],owner,block.kind,str(index)),
                'kind':block.kind,'values':values(block),'source':block.source,
                'children':[detail(c,owner+'/'+block.kind,i) for i,c in enumerate(block.children) if c.kind!='lifecycle']}
    existing={r['address']:r for r in facts['resources']}
    counts=Counter('.'.join(b.labels) for b in parsed if b.kind=='resource')
    coverage=[]; blocks={}
    for b in parsed:
        if b.kind!='resource': continue
        address='.'.join(b.labels)
        conflicting=counts[address]>1 or any(d['code']=='duplicate-attribute' and d['source']['path']==b.source['path'] and b.source['line']<=d['source']['line']<=b.source['endLine'] for d in facts['diagnostics'])
        coverage.append({'address':address,'resourceType':b.labels[0],'source':b.source,'status':'conflicting' if conflicting else 'catalogued'})
        if conflicting: continue
        blocks[address]=b
        if address not in existing:
            existing[address]={'id':reader.stable_id('node',case['source'],address),'address':address,'resourceType':b.labels[0],
                'localName':b.labels[1],'role':'service','typeLabel':b.labels[0].removeprefix('azurerm_').replace('_',' '),
                'source':b.source,'values':values(b),'blocks':[detail(c,address,i) for i,c in enumerate(b.children) if c.kind!='lifecycle'],'dynamicBlocks':[]}
    # Safe defaults are shown as defaults, never evaluated deployment inputs.
    defaults={d['name']:d for d in facts['defaults']}
    for b in parsed:
        if b.kind!='variable' or b.labels[0] in defaults: continue
        name=b.labels[0]; a=b.attributes.get('default')
        value=({'state':'sensitive','display':'Sensitive default omitted','source':b.source,'references':[]} if 'var.'+name in sensitive
               else reader.project_value(a,sensitive) if a else None)
        defaults[name]={'name':name,'required':a is None,'default':value,'source':b.source}
    facts['resources']=sorted(existing.values(),key=lambda r:r['address'])
    facts['coverage']=sorted(coverage,key=lambda r:(r['address'],r['source']['path'],r['source']['line']))
    facts['defaults']=sorted(defaults.values(),key=lambda d:d['name'])
    edges={e['id']:e for e in facts['relationships']}
    for address,b in blocks.items():
        for nested in reader.walk_blocks([b]):
            for key,a in nested.attributes.items():
                # References are recorded without copying secret-bearing literal values.
                if SECRET.search(key): continue
                for ref in a.references:
                    if ref not in existing or ref==address: continue
                    kind='deployment-dependency' if key=='depends_on' else 'configured-reference'
                    eid=reader.stable_id('edge',case['source'],address,ref,str(a.source['line']),key)
                    edges[eid]={'id':eid,'kind':kind,'from':address,'to':ref,'via':address,'detailId':'','source':a.source,'field':key}
    facts['relationships']=sorted(edges.values(),key=lambda e:e['id'])
    facts['projection']='Target-specific reviewed composition catalog; safe field allowlist, complete declaration ledger. No general Azure adapter claim.'
    manifest['sourceRevision']=reader.git_revision(root)
    manifest['generatedAtUtc']=TIME
    manifest['reference']=case['reference']
    manifest['authoring']={p.name:digest(p.read_bytes()) for p in sorted(HERE.iterdir()) if p.suffix in {'.py','.json'}}
    return facts,manifest,blocks

class Scene:
    def __init__(self,key,title,subtitle,facts,width=1560,height=1050):
        self.key,self.title,self.subtitle=key,title,subtitle
        self.facts=facts; self.rows={r['address']:r for r in facts['resources']}
        self.data={'id':key,'title':title,'subtitle':subtitle,'status':facts['status'],'width':width,'height':height,'mode':'curated','items':[],'edges':[],'notes':[]}
    def item(self,key,kind,rect,label,refs=(),parent=None,detail='',icon=None,tone='network',binding=None):
        if any(ref not in self.rows for ref in refs): raise ValueError('Missing source resource: '+str(refs))
        entry={'id':key,'kind':kind,'rect':list(rect),'label':label,'refs':list(refs),'parent':parent,'detail':detail,'icon':icon,'tone':tone}
        if binding: entry['binding']=binding
        self.data['items'].append(entry); return key
    def box(self,key,address,rect,label,detail='',parent=None,tone='network'):
        typ=self.rows[address]['resourceType']
        return self.item(key,'boundary',rect,label,[address],parent,detail,typ,tone)
    def symbol(self,key,address,x,y,label,detail='',parent=None,icon=None,refs=(),width=176):
        typ=self.rows[address]['resourceType']
        return self.item(key,'symbol',(x,y,width,118),label,[address,*refs],parent,detail,icon or typ)
    def note(self,x,y,width,title,body,tone='control'):
        self.data['notes'].append({'x':x,'y':y,'width':width,'title':title,'body':body,'tone':tone})
    def edge(self,start,end,label,points,tone='network',refs=(),evidence=None,ports=None):
        if not refs and not evidence: raise ValueError('Connector needs evidence')
        for ref in refs:
            if ref not in self.rows: raise ValueError('Missing edge evidence '+ref)
        self.data['edges'].append({'id':'edge.'+str(len(self.data['edges'])+1),'from':start,'to':end,'label':label,'points':points,
                                  'tone':tone,'refs':list(refs),'evidence':evidence or [],'ports':ports})
    def finish(self):
        ids={i['id'] for i in self.data['items']}
        assert len(ids)==len(self.data['items'])
        items={i['id']:i for i in self.data['items']}
        for item in items.values():
            x,y,w,h=item['rect']
            assert 0<=x and 140<=y and x+w<=self.data['width'] and y+h<=self.data['height']-60,item['id']
            if item['parent']:
                p=items[item['parent']]; px,py,pw,ph=p['rect']
                assert px<=x and py<=y and x+w<=px+pw and y+h<=py+ph,(item['id'],'outside parent')
        for edge in self.data['edges']:
            assert edge['from'] in ids and edge['to'] in ids
            assert len(edge['points'])>=2
        badges=[]
        for edge in self.data['edges']:
            segments=sorted(zip(edge['points'],edge['points'][1:]),key=lambda p:abs(p[1][0]-p[0][0])+abs(p[1][1]-p[0][1]),reverse=True)
            found=None
            for first,last in segments:
                if abs(first[0]-last[0])+abs(first[1]-last[1])<40: continue
                for ratio in (.5,.3,.7,.2,.8):
                    x=first[0]+ratio*(last[0]-first[0]);y=first[1]+ratio*(last[1]-first[1])
                    if any(abs(x-bx)<30 and abs(y-by)<30 for bx,by in badges): continue
                    if any(i['kind']=='symbol' and i['rect'][0]-14<x<i['rect'][0]+i['rect'][2]+14 and i['rect'][1]-14<y<i['rect'][1]+i['rect'][3]+14 for i in items.values()): continue
                    found=[x,y];break
                if found: break
            if not found: raise ValueError('No clear connector badge position')
            edge['badge']=found;badges.append(found)
        return self.data

def svg_scene(scene,icons,rows):
    ns='http://www.w3.org/2000/svg'
    keys=[textwrap.wrap(str(i+1)+'. '+e['label'],170) for i,e in enumerate(scene['edges'])]
    height=scene['height']+80+sum(len(lines)*20+8 for lines in keys)
    svg=ET.Element('svg',xmlns=ns,viewBox=f"0 0 {scene['width']} {height}",role='img')
    ET.SubElement(svg,'title').text=scene['title']
    ET.SubElement(svg,'desc').text=scene['subtitle']+' Source declarations, not verified runtime traffic.'
    ET.SubElement(svg,'rect',width='100%',height='100%',fill='#ffffff')
    def text(parent,x,y,value,size=14,color='#17324b',bold=False,anchor='start'):
        ET.SubElement(parent,'text',x=str(x),y=str(y),fill=color,attrib={'font-family':'Segoe UI,Arial,sans-serif','font-size':str(size),'font-weight':'600' if bold else '400','text-anchor':anchor}).text=value
    text(svg,44,38,'AZURE ARCHITECTURE  /  '+scene['id'].replace('-',' ').upper(),12,'#0078b8',True)
    ET.SubElement(svg,'rect',x=str(scene['width']-280),y='19',width='236',height='28',rx='5',fill='#fff0ce')
    text(svg,scene['width']-162,38,scene['status'].replace('-',' ').upper(),11,'#725111',True,'middle')
    text(svg,44,79,scene['title'],29,bold=True)
    text(svg,44,110,scene['subtitle'],14,'#526779')
    defs=ET.SubElement(svg,'defs')
    for name,color in COLORS.items():
        marker=ET.SubElement(defs,'marker',id='arrow-'+name,viewBox='0 0 10 10',refX='9',refY='5',markerWidth='7',markerHeight='7',orient='auto-start-reverse')
        ET.SubElement(marker,'path',d='M0 0L10 5L0 10z',fill=color)
    for item in scene['items']:
        if item['kind'] not in {'boundary','zone'}: continue
        x,y,w,h=item['rect']; color=COLORS[item['tone']]
        g=ET.SubElement(svg,'g',attrib={'data-item':item['id'],'data-refs':json.dumps(item['refs'])})
        ET.SubElement(g,'rect',x=str(x),y=str(y),width=str(w),height=str(h),rx='10',fill='#f4f9fd' if item['kind']=='boundary' else '#fafbfc',stroke=color if item['kind']=='boundary' else '#cbd6df',attrib={'stroke-width':'1.5','stroke-dasharray':'7 5' if item['kind']=='zone' or any('count' in rows[r]['values'] or 'for_each' in rows[r]['values'] for r in item['refs']) else 'none'})
        offset=16
        if item['icon']:
            ET.SubElement(g,'image',x=str(x+15),y=str(y+13),width='26',height='26',href=icons[item['icon']],preserveAspectRatio='xMidYMid meet'); offset=52
        text(g,x+offset,y+31,item['label'],16,color,True)
        if item['detail']: text(g,x+16,y+55,item['detail'],12,'#526779')
    for edge in scene['edges']:
        color=COLORS[edge['tone']]
        g=ET.SubElement(svg,'g',attrib={'data-edge':edge['id']})
        ET.SubElement(g,'polyline',points=' '.join(f'{x},{y}' for x,y in edge['points']),fill='none',stroke=color,attrib={'stroke-width':'2','stroke-dasharray':'6 5' if edge['tone'] in {'identity','dependency'} else 'none','marker-end':'url(#arrow-'+edge['tone']+')'})
        ET.SubElement(g,'title').text=edge['label']
        # Numbered connectors keep exact relationship text in a readable key below the image.
        mx,my=edge['badge']
        ET.SubElement(g,'circle',cx=str(mx),cy=str(my),r='12',fill='#ffffff',stroke=color,attrib={'stroke-width':'1.5'})
        text(g,mx,my+4,edge['id'].split('.')[-1],11,color,True,'middle')
    for item in scene['items']:
        if item['kind']!='symbol': continue
        x,y,w,h=item['rect']; cx=x+w/2
        g=ET.SubElement(svg,'g',attrib={'data-item':item['id'],'data-refs':json.dumps(item['refs'])})
        ET.SubElement(g,'title').text='\n'.join(item['refs'])
        ET.SubElement(g,'rect',x=str(x),y=str(y),width=str(w),height=str(h),rx='7',fill='#ffffff',opacity='.95')
        ET.SubElement(g,'image',x=str(cx-27),y=str(y+3),width='54',height='54',href=icons[item['icon']],preserveAspectRatio='xMidYMid meet')
        label_lines=item['label'].split('\n')
        for i,line in enumerate(label_lines): text(g,cx,y+78+18*i,line,15,bold=True,anchor='middle')
        for i,line in enumerate(item['detail'].split('\n')):
            if line: text(g,cx,y+100+18*(len(label_lines)-1)+15*i,line,11,'#526779',anchor='middle')
    for note in scene['notes']:
        x,y,w=note['x'],note['y'],note['width']
        text(svg,x,y,note['title'],14,COLORS[note['tone']],True)
        for i,line in enumerate(textwrap.wrap(note['body'],max(20,int(w/7)))): text(svg,x,y+24+i*20,line,13,'#526779')
    text(svg,44,scene['height']-29,'Solid: configured references  ·  Green dashed: identity / role  ·  Gray dashed: diagnostics / ordering  ·  Numbers: relationship key  ·  Conditions remain symbolic',12,'#526779')
    ET.SubElement(svg,'line',x1='44',x2=str(scene['width']-44),y1=str(scene['height']),y2=str(scene['height']),stroke='#dce5ed')
    text(svg,44,scene['height']+32,'Configured relationships',16,bold=True)
    y=scene['height']+59
    for lines in keys:
        for line in lines:
            text(svg,44,y,line,13,'#526779'); y+=20
        y+=8
    return ET.tostring(svg,encoding='utf-8',xml_declaration=True)

def drawio_scene(scene,icons,rows):
    page=ET.Element('diagram',id=scene['id'],name=scene['title'])
    model=ET.SubElement(page,'mxGraphModel',page='1',pageWidth=str(scene['width']),pageHeight=str(scene['height']+len(scene['edges'])*26+110))
    root=ET.SubElement(model,'root'); ET.SubElement(root,'mxCell',id='0'); ET.SubElement(root,'mxCell',id='1',parent='0')
    items={i['id']:i for i in scene['items']}
    def cell(key,value,rect,style,parent='1',**extra):
        c=ET.SubElement(root,'mxCell',id=key,value=value,style=style,parent=parent,vertex='1',**extra)
        x,y,w,h=rect
        ET.SubElement(c,'mxGeometry',x=str(x),y=str(y),width=str(w),height=str(h),attrib={'as':'geometry'}); return c
    cell('heading',scene['title'],(44,40,scene['width']-88,40),'text;html=0;align=left;verticalAlign=top;fontSize=29;')
    cell('subtitle',scene['subtitle'],(44,92,scene['width']-88,30),'text;html=0;align=left;verticalAlign=top;fontSize=14;fontColor=#526779;')
    cell('status',scene['status'].replace('-',' ').upper(),(scene['width']-280,2,236,26),'rounded=1;html=0;fillColor=#FFF0CE;strokeColor=none;fontColor=#725111;fontSize=11;')
    for item in scene['items']:
        x,y,w,h=item['rect']; parent=item['parent'] or '1'
        if item['parent']:
            px,py,_,_=items[parent]['rect']; x-=px; y-=py
        boundary=item['kind'] in {'boundary','zone'}
        style=('rounded=1;fillColor=#F4F9FD;strokeColor='+COLORS[item['tone']]+';align=left;verticalAlign=top;spacingTop=12;spacingLeft=52;fontSize=16;' if boundary
               else 'group;fillColor=none;strokeColor=none;')
        if item['kind']=='zone' or boundary and any('count' in rows[r]['values'] or 'for_each' in rows[r]['values'] for r in item['refs']): style+='dashed=1;'
        cell(item['id'],item['label']+'\n'+item['detail'] if boundary else '',(x,y,w,h),style,parent,adlcRefs=json.dumps(item['refs']))
        if item['icon']:
            raw=base64.b64decode(icons[item['icon']].split(',',1)[1]).decode('utf-8-sig')
            cell(item['id']+'.icon','',(15,13,26,26) if boundary else (w/2-27,3,54,54),'shape=image;imageAspect=1;image=data:image/svg+xml,'+quote(raw,safe='')+';',item['id'])
        if not boundary:
            cell(item['id']+'.label',item['label']+'\n'+item['detail'],(0,63,w,55),'text;html=0;align=center;verticalAlign=top;whiteSpace=wrap;fontSize=14;',item['id'])
    for edge in scene['edges']:
        points=edge['points']; src=items[edge['from']]['rect']; dst=items[edge['to']]['rect']
        style='edgeStyle=none;html=0;endArrow=block;strokeWidth=2;strokeColor='+COLORS[edge['tone']]+';'
        if edge['tone'] in {'identity','dependency'}: style+='dashed=1;'
        style+=f'exitX={(points[0][0]-src[0])/src[2]};exitY={(points[0][1]-src[1])/src[3]};entryX={(points[-1][0]-dst[0])/dst[2]};entryY={(points[-1][1]-dst[1])/dst[3]};'
        c=ET.SubElement(root,'mxCell',id=edge['id'],value='',edge='1',parent='1',source=edge['from'],target=edge['to'],style=style,adlcEvidence=json.dumps(edge['evidence']),adlcRefs=json.dumps(edge['refs']))
        geo=ET.SubElement(c,'mxGeometry',relative='1',attrib={'as':'geometry'})
        arr=ET.SubElement(geo,'Array',attrib={'as':'points'})
        for x,y in points[1:-1]: ET.SubElement(arr,'mxPoint',x=str(x),y=str(y))
        bx,by=edge['badge']
        cell(edge['id']+'.badge',edge['id'].split('.')[-1],(bx-12,by-12,24,24),'ellipse;html=0;fillColor=#FFFFFF;strokeColor='+COLORS[edge['tone']]+';fontColor='+COLORS[edge['tone']]+';fontSize=11;',adlcPresentationFor=edge['id'])
    for i,note in enumerate(scene['notes']):
        cell('note.'+str(i),note['title']+'\n'+note['body'],(note['x'],note['y']-16,note['width'],100),'text;html=0;align=left;verticalAlign=top;whiteSpace=wrap;fontSize=13;')
    for i,edge in enumerate(scene['edges']):
        cell('key.'+str(i),str(i+1)+'. '+edge['label'],(44,scene['height']+25*i,scene['width']-88,24),'text;html=0;align=left;fontSize=13;')
    return page

def source_link(source):
    return '../../../../../'+quote(source['path'],safe='/')+'#L'+str(source['line'])

def render_html(case,facts,scenes,manifest):
    esc=html.escape; rows={r['address']:r for r in facts['resources']}
    def evidence(ref):
        row=rows[ref]; return '<a href="'+source_link(row['source'])+'">'+esc(ref)+'</a>'
    def table(headers,entries):
        return '<div class="table"><table><thead><tr>'+''.join('<th>'+esc(h)+'</th>' for h in headers)+'</tr></thead><tbody>'+''.join('<tr>'+''.join('<td>'+v+'</td>' for v in row)+'</tr>' for row in entries)+'</tbody></table></div>'
    sections=[]
    for scene in scenes:
        legend=table(['#','Configured relationship','Source'],[(str(i+1),esc(e['label']),'<br>'.join(evidence(r) for r in e['refs'])) for i,e in enumerate(scene['edges'])])
        sections.append('<section id="'+scene['id']+'"><div class="section-heading"><div><p class="eyebrow">'+esc(scene['id'].replace('-',' '))+'</p><h2>'+esc(scene['title'])+'</h2><p>'+esc(scene['subtitle'])+'</p></div><a class="button" href="'+scene['id']+'.svg">Open SVG</a></div><a class="diagram" href="'+scene['id']+'.svg"><img alt="'+esc(scene['title'])+'" src="'+scene['id']+'.svg"></a><details><summary>Read the '+str(len(scene['edges']))+' numbered connections</summary>'+legend+'</details></section>')
    def settings(resource):
        entries=[]
        def visit(values,prefix=''):
            for k,v in values.items(): entries.append((esc(prefix+k),esc(reader.value_text(v)),'<a href="'+source_link(v['source'])+'">Source</a>'))
        visit(resource['values'])
        def nested(block,prefix=''):
            name=prefix+block['kind']+' / '; visit(block['values'],name)
            for child in block['children']: nested(child,name)
        for b in resource['blocks']: nested(b)
        for dynamic in resource.get('dynamicBlocks',[]):
            if dynamic.get('template'): nested(dynamic['template'],'conditional / ')
        return table(['Setting','Declared value or expression','Evidence'],entries)
    configs=[]
    for row in facts['resources']:
        configs.append('<details class="resource" id="'+row['id']+'" data-search="'+esc(row['address'])+'"><summary>'+esc(row['address'])+'</summary><p>'+evidence(row['address'])+'</p>'+settings(row)+'</details>')
    sections.append('<section id="configuration"><p class="eyebrow">Engineering reference</p><h2>Configuration explorer</h2><p>Declared values and symbolic expressions. Defaults are listed separately; secret-bearing fields are excluded.</p><label>Find a resource <input id="search" type="search" placeholder="AKS, route, cosmos, private_endpoint…"></label><p id="count"></p>'+''.join(configs)+'</section>')
    ledger=[]
    for row in facts['coverage']:
        views=[s['id'] for s in scenes if any(row['address'] in n['refs'] for n in s['items'])]
        ledger.append((esc(row['address']),esc(row['status']),esc(', '.join(views) or 'Configuration / ledger only'),'<a href="'+source_link(row['source'])+'">Source</a>'))
    sections.append('<section id="inventory"><h2>Complete declaration ledger</h2><p>Every declaration is accounted for, including conflicts and resources aggregated or omitted from a drawing.</p>'+table(['Declaration','Source status','Visible in','Evidence'],ledger)+'</section>')
    defaults=[(esc(d['name']),esc(reader.value_text(d['default'])) if d['default'] else 'Required; no default') for d in facts['defaults']]
    sections.append('<section id="defaults"><h2>Input defaults</h2><p>Examples declared in the code. No deployment input files, plans or live Azure values were read.</p>'+table(['Input','Declared default'],defaults)+'</section>')
    diagnostic_rows=[(esc(d['severity']),esc(d['code']),esc(d['subject']),'<a href="'+source_link(d['source'])+'">Source</a>') for d in facts['diagnostics']]
    sections.append('<section id="findings"><h2>Source findings &amp; reference differences</h2>'+''.join('<p class="finding">'+esc(n)+'</p>' for n in case['notes'])+table(['Severity','Finding','Subject','Evidence'],diagnostic_rows)+'</section>')
    nav=''.join('<a href="#'+s['id']+'">'+esc(s['id'].replace('-',' ').title())+'</a>' for s in scenes)+'<a href="#configuration">Configuration</a><a href="#inventory">Inventory</a><a href="#findings">Findings</a>'
    css='''*{box-sizing:border-box}body{margin:0;background:#f3f6f9;color:#17324b;font:16px/1.6 "Segoe UI",Arial,sans-serif}header{background:#102c46;color:white;padding:44px max(4vw,24px)}header h1{font-size:38px;line-height:1.2;margin:12px 0}header p{max-width:1050px}header a{color:#bce7ff}.eyebrow{font-size:12px;font-weight:600;letter-spacing:1.8px;text-transform:uppercase;color:#0078b8}header .eyebrow{color:#a9dfff}.badge{display:inline-block;background:#ffedc3;color:#604813;padding:4px 12px;border-radius:5px}.button{border:1px solid #b9cbd9;padding:7px 14px;border-radius:6px;text-decoration:none;white-space:nowrap}nav{display:flex;gap:25px;padding:18px 4vw;background:white;border-bottom:1px solid #d7e1e9;flex-wrap:wrap;position:sticky;top:0;z-index:3}a{color:#006ca8;text-underline-offset:3px}main{max-width:1660px;margin:auto;padding:28px}section{background:#fff;border:1px solid #dce5ed;border-radius:12px;padding:28px;margin-bottom:28px;scroll-margin-top:90px}h2{font-size:25px;line-height:1.3;margin:5px 0 10px}.section-heading{display:flex;gap:20px;align-items:center;justify-content:space-between}.section-heading p{color:#526779;margin:5px 0}.diagram{display:block;margin-top:12px}.diagram img{display:block;width:100%;height:auto}details{border-top:1px solid #dce5ed;padding:14px 0}summary{cursor:pointer;font-weight:600;overflow-wrap:anywhere}.table{overflow-x:auto}table{border-collapse:collapse;width:100%;font-size:14px}td,th{padding:10px 12px;border-bottom:1px solid #dce5ed;text-align:left;vertical-align:top;overflow-wrap:anywhere;max-width:650px}th{background:#f0f5f9}input{padding:10px;margin:12px;border:1px solid #aebfce;border-radius:5px;min-width:300px}.finding{padding:14px 18px;border-left:3px solid #bb741d;background:#fff9ed}footer{padding:0 28px 30px;color:#526779}@media(max-width:700px){main{padding:10px}section{padding:12px}.section-heading{display:block}header h1{font-size:29px}input{min-width:180px;max-width:100%}nav{position:static}}@media print{nav,input,label,.button{display:none}header{background:white;color:#17324b}section{border:0;break-before:page}details{break-inside:avoid}.diagram img{max-height:85vh}}'''
    script="""const input=document.querySelector('#search');const rows=[...document.querySelectorAll('.resource')];function filter(){let count=0;for(const r of rows){r.hidden=!r.dataset.search.toLowerCase().includes(input.value.toLowerCase());if(!r.hidden)count++;}document.querySelector('#count').textContent=count+' resources';}input.addEventListener('input',filter);filter();"""
    script_hash=base64.b64encode(hashlib.sha256(script.encode()).digest()).decode()
    policy="default-src 'none'; img-src 'self' data:; style-src 'unsafe-inline'; script-src 'sha256-"+script_hash+"'; base-uri 'none'; form-action 'none'"
    return ('<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="'+esc(policy,quote=True)+'"><title>'+esc(case['title'])+'</title><style>'+css+'</style></head><body><header><p class="eyebrow">Architecture portfolio · Terraform source</p><h1>'+esc(case['title'])+'</h1><span class="badge">'+esc(facts['status'].replace('-',' ').title())+'</span><p>'+esc(case['summary'])+'</p><p><a href="architecture.drawio">Editable Draw.io · '+str(len(scenes))+' sheets</a> &nbsp; · &nbsp; <a href="'+esc(case['reference']['original'])+'">Original Microsoft architecture</a> &nbsp; · &nbsp; <a href="validation-summary.json">Validation</a> &nbsp; · &nbsp; <a href="composition.json">Saved composition</a></p><p>Source declarations and configured relationships. Conditional resources remain symbolic; connections do not establish deployed traffic or effective access.</p></header><nav>'+nav+'</nav><main>'+''.join(sections)+'</main><footer>Source: '+esc(case['source'])+' · Logical generation time '+TIME+' · Local source links include line anchors; support depends on your viewer.</footer><script>'+script+'</script></body></html>\n').encode()

def build(root,toolkit,case,icons_pack):
    import recipes
    facts,manifest,blocks=catalog(root,case)
    scenes=recipes.build(case['id'],facts,blocks)
    icons=runtime.unpack_icons(icons_pack)
    needed={i['icon'] for s in scenes for i in s['items'] if i['icon']}
    missing=needed-icons.keys()
    if missing: raise ValueError('Ask the user for these missing icons: '+', '.join(sorted(missing)))
    rows={r['address']:r for r in facts['resources']}
    graph=runtime.graph(facts,manifest,case['title'],TIME)
    graph['provenance']['generator']='target-composition-pilot/1.0.0'
    graph['limitations']=[facts['projection'],'Source only; providers and deployment inputs were not evaluated.','Curated compositions; visual acceptance remains separate from source checks.']
    assert not engine.lint_model(graph)
    files={'facts.json':jb(facts),'model.json':jb(graph),'source-manifest.json':jb(manifest),'composition.json':jb({'version':'1.0.0','scenes':scenes}),
           'case.json':jb(case),'index.html':render_html(case,facts,scenes,manifest)}
    mx=ET.Element('mxfile',host='local-source-composer')
    for scene in scenes:
        files[scene['id']+'.svg']=svg_scene(scene,icons,rows)
        mx.append(drawio_scene(scene,icons,rows))
    files['architecture.drawio']=ET.tostring(mx,encoding='utf-8',xml_declaration=True)
    mapping={key:icons_pack['manifest']['iconMap'][key] for key in sorted(needed)}
    files['icon-manifest.json']=jb({'version':'1.0.0','iconMap':mapping})
    for record in mapping.values(): files[record['path']]=icons_pack['files'][record['path']]
    files['coverage.json']=jb({'declarations':facts['coverage'],'views':[{'view':s['id'],'selectedResources':sorted({r for i in s['items'] for r in i['refs']}),
        'omittedResources':sorted(set(rows)-{r for i in s['items'] for r in i['refs']}),'aggregations':[{ 'item':i['id'],'resources':i['refs']} for i in s['items'] if len(i['refs'])>1]} for s in scenes]})
    files['validation-summary.json']=jb({'generator':'target-composition-pilot/1.0.0','status':facts['status'],'declarations':len(facts['coverage']),
        'resources':len(rows),'views':[s['id'] for s in scenes],'graphContract':'passed','icons':'complete','visualReview':'separate receipt',
        'providerValidation':'not-run','cloudValidation':'not-run','files':{k:digest(v) for k,v in sorted(files.items())}})
    return files

def main():
    p=argparse.ArgumentParser()
    p.add_argument('--target-root',required=True);p.add_argument('--toolkit-root',required=True)
    p.add_argument('--icon-root');p.add_argument('--case',required=True);p.add_argument('--out');p.add_argument('--replay-package')
    p.add_argument('--preview-json',action='store_true')
    a=p.parse_args();root=Path(a.target_root).resolve();toolkit=Path(a.toolkit_root).resolve()
    if root==toolkit or root.is_relative_to(toolkit) or toolkit.is_relative_to(root): raise ValueError('Roots must be distinct siblings')
    if not HERE.is_relative_to(root/'ADLC_Docs'): raise ValueError('Authoring must remain target-owned')
    boot(toolkit)
    case=next(c for c in json.loads((HERE/'cases.json').read_text()) if c['id']==a.case)
    icons=(runtime.load_packaged_icons(root,a.replay_package) if a.replay_package else runtime.prepare_icons(a.icon_root,json.loads((HERE/'icons.json').read_text())))
    files=build(root,toolkit,case,icons)
    if a.replay_package:
        folder=architecture.relative_file(root,a.replay_package+'/source-manifest.json').parent
        saved=json.loads((folder/'source-manifest.json').read_text());current=json.loads(files['source-manifest.json'])
        if saved!=current: raise ValueError('Stale source/runtime/authoring fingerprints; review a new baseline')
        old={p.relative_to(folder).as_posix():p.read_bytes() for p in folder.rglob('*') if p.is_file()}
        if old!=files: raise ValueError('Replay differs')
        print(json.dumps({'case':a.case,'byteIdentical':True,'files':len(files)}))
    elif a.preview_json:
        print(json.dumps({k:base64.b64encode(v).decode() for k,v in files.items()}))
    else:
        if not a.out: raise ValueError('Supply an explicit new output directory')
        out=architecture.architecture_output(root,a.out)
        for name in sorted(files): print('Planned output: '+str(out/name),flush=True)
        engine.publish_bundle(out,files)
        print(json.dumps({'case':a.case,'files':len(files),'out':a.out}))

if __name__=='__main__':
    sys.modules['compose']=sys.modules[__name__]
    main()
