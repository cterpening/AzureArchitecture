"""Source, composition and repeatability checks for the ten-case evaluation batch."""
import copy
import json
import re
import xml.etree.ElementTree as ET
from unittest.mock import patch
import run
import recipes

EXPECTED=dict(zip([c['id'] for c in run.cases()],[62,58,47,35,32,29,23,22,19,19]))

def crosses(first,last,rect):
    x,y,w,h=rect
    return ((first[0]==last[0] and x<first[0]<x+w and max(min(first[1],last[1]),y)<min(max(first[1],last[1]),y+h)) or
            (first[1]==last[1] and y<first[1]<y+h and max(min(first[0],last[0]),x)<min(max(first[0],last[0]),x+w)))

def validate(root,toolkit,icons,case):
    failures=[];checks=0
    def check(value,label):
        nonlocal checks
        checks+=1
        if not value:failures.append(label)
    f,m,b=run.catalog(root,case);rows={r['address']:r for r in f['resources']}
    scenes=recipes.build(case['id'],f,b)
    types=icons['manifest']['iconMap'];missing=sorted({i['icon'] for s in scenes for i in s['items'] if i['icon']}-types.keys())
    if missing:return {'case':case['id'],'checks':0,'failures':['Pending icon approval: '+', '.join(missing)],'iconApprovalPending':True}
    files=run.compose.build(root,toolkit,case,icons);second=run.compose.build(root,toolkit,case,icons)
    check(files==second,'deterministic rebuild')
    directory=m['sourceDirectory']
    count=sum(len(re.findall(r'^resource\s+"[^"\n]+"\s+"[^"\n]+"',p.read_text(encoding='utf-8-sig'),re.M)) for p in (root/directory).glob('*.tf'))
    check(len(f['coverage'])==count==EXPECTED[case['id']],'independent declaration count')
    check(not run.compose.engine.lint_model(json.loads(files['model.json'])),'canonical graph contract')
    check(all(row['address'] not in rows for row in f['coverage'] if row['status']=='conflicting'),'no conflicting resource winner')
    check(all('value' not in row['values'] for row in rows.values() if row['resourceType']=='azurerm_key_vault_secret'),'secret values excluded')
    check(all('app_settings' not in row['values'] for row in rows.values()),'raw app settings excluded')
    check(len(scenes)==2,'two distinct views')
    mx=ET.fromstring(files['architecture.drawio']);check(len(mx)==len(scenes),'Draw.io sheet count')
    for scene in scenes:
        items={i['id']:i for i in scene['items']}
        svg=ET.fromstring(files[scene['id']+'.svg']);visible=' '.join(' '.join(svg.itertext()).split())
        check(scene['status'].replace('-',' ').upper() in visible,'SVG source status '+scene['id'])
        check(all(' '.join(e['label'].split()) in visible for e in scene['edges']),'standalone key '+scene['id'])
        check(len(svg.findall('.//{http://www.w3.org/2000/svg}image'))==sum(bool(i['icon']) for i in items.values()),'icons present '+scene['id'])
        page=next(p for p in mx if p.get('id')==scene['id']);cells={c.get('id'):c for c in page[0][0]}
        check(len(cells)==len(page[0][0]),'unique Draw.io IDs '+scene['id'])
        for item in items.values():
            check(set(item['refs'])<=rows.keys(),'source bindings '+item['id'])
            check(json.loads(cells[item['id']].get('adlcRefs'))==item['refs'],'editable binding '+item['id'])
            if item['kind']=='symbol':
                ancestors=set();parent=item['parent']
                while parent:
                    ancestors.add(parent);parent=items[parent]['parent']
                x,y,w,h=item['rect']
                check(not any(max(x,j['rect'][0])<min(x+w,j['rect'][0]+j['rect'][2]) and max(y,j['rect'][1])<min(y+h,j['rect'][1]+j['rect'][3]) for j in items.values() if j['id']!=item['id'] and j['id'] not in ancestors),'symbol avoids unrelated items '+scene['id']+'/'+item['id'])
            if item['parent'] and items[item['parent']]['kind']=='boundary':
                parent=items[item['parent']];pr=parent['refs'][0]
                for ref in item['refs']:
                    typ=rows[ref]['resourceType'];ptyp=rows[pr]['resourceType']
                    if typ=='azurerm_subnet' and ptyp=='azurerm_virtual_network':
                        check(pr in b[ref].attributes['virtual_network_name'].references,'subnet membership '+ref)
                if item['kind']=='symbol' and rows[pr]['resourceType']=='azurerm_subnet':
                    ref=item['refs'][0]
                    direct=[v for n in run.compose.reader.walk_blocks([b[ref]]) for k,v in n.attributes.items() if k in {'subnet_id','vnet_subnet_id','delegated_subnet_id'}]
                    via=[]
                    if 'network_interface_ids' in b[ref].attributes:
                        for nic in b[ref].attributes['network_interface_ids'].references:
                            if nic in b:via += [v for n in run.compose.reader.walk_blocks([b[nic]]) for k,v in n.attributes.items() if k=='subnet_id']
                    check(any(pr in v.references for v in direct+via),'service subnet evidence '+ref)
        for edge in scene['edges']:
            check(cells[edge['id']].get('source')==edge['from'] and cells[edge['id']].get('target')==edge['to'],'editable endpoints '+edge['id'])
            for evidence in edge['evidence']:
                p=recipes.proof(b,evidence['owner'].removeprefix('azurerm_'),evidence['field'],evidence['target'].removeprefix('azurerm_'))
                check(p==evidence,'exact connector source proof '+edge['id'])
                check(any(e['from']==p['owner'] and e['to']==p['target'] and e['field']==p['field'] for e in f['relationships']),'canonical reference coverage '+edge['id'])
            check(not any(crosses(p,q,item['rect']) for p,q in zip(edge['points'],edge['points'][1:]) for item in items.values() if item['kind']=='symbol' and item['id'] not in {edge['from'],edge['to']}),'connector avoids unrelated symbols '+scene['id']+'/'+edge['id'])
        badges=[e['badge'] for e in scene['edges']]
        check(all(abs(x-u)>=30 or abs(y-v)>=30 for i,(x,y) in enumerate(badges) for u,v in badges[i+1:]),'badge separation '+scene['id'])
    if case['id']=='gaming-platform':
        check(not any(n.kind=='virtual_network_configuration' for n in b['azurerm_api_management.main'].children),'APIM not injected into the declared APIM subnet')
        check('azurerm_storage_account.assets' in b['azurerm_cdn_frontdoor_origin.storage'].attributes['host_name'].references,'Front Door storage origin')
    if case['id']=='mission-critical-platform':check(not any(k.startswith(('azurerm_cdn_frontdoor_origin.','azurerm_cdn_frontdoor_route.','azurerm_cdn_frontdoor_origin_group.')) for k in rows),'missing Front Door routing remains absent')
    if case['id']=='synapse-platform':check(not any(k.startswith('azurerm_private_endpoint.') for k in rows),'private endpoint flag does not manufacture endpoints')
    if case['id']=='postgresql-platform':
        check(rows['azurerm_postgresql_flexible_server_configuration.ssl_min_version']['values']['value']['value']=='TLSv1.2','exact TLS tuning value')
        check(not any(k.startswith('azurerm_postgresql_flexible_server_active_directory_administrator.') for k in rows),'no invented Entra administrator')
    original,manifest=run.compose.reader.extract(root,directory,'terraform');stale=copy.deepcopy(manifest);stale['files'][0]['sha256']='0'*64
    with patch.object(run.compose.reader,'extract',return_value=(original,stale)):
        try:run.catalog(root,case);check(False,'stale source rejected')
        except ValueError:check(True,'stale source rejected')
    broken=copy.deepcopy(b);first=next(e['evidence'][0] for s in scenes for e in s['edges'])
    for n in run.compose.reader.walk_blocks([broken[first['owner']]]):
        if first['field'] in n.attributes:n.attributes[first['field']].references=[]
    try:recipes.proof(broken,first['owner'].removeprefix('azurerm_'),first['field'],first['target'].removeprefix('azurerm_'));check(False,'changed connector rejected')
    except ValueError:check(True,'changed connector rejected')
    coverage=json.loads(files['coverage.json'])
    for view in coverage['views']:check(set(view['selectedResources'])|set(view['omittedResources'])==rows.keys() and not set(view['selectedResources'])&set(view['omittedResources']),'full view coverage '+view['view'])
    for name,digest in json.loads(files['validation-summary.json'])['files'].items():check(run.compose.digest(files[name])==digest,'output hash '+name)
    return {'case':case['id'],'checks':checks,'failures':failures,'declarations':len(f['coverage']),'cataloguedResources':len(rows),'sourceStatus':f['status'],'views':len(scenes),'sourceFiles':len(m['files'])}
