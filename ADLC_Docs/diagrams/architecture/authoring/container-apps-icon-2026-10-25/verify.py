"""Independent source-count, evidence, coverage and export checks."""
import copy
import json
import re
import xml.etree.ElementTree as ET
from unittest.mock import patch
import source
import layout
import build

def verify(case,pack):
    failures=[];checks=0
    def check(value,label):
        nonlocal checks
        checks+=1
        if not value:failures.append(label)
    files,pages,facts,blocks=build.package(case,pack)
    directory=facts['sourceDirectory']
    count=sum(len(re.findall(r'^resource\s+"[^"\n]+"\s+"[^"\n]+"',p.read_text(encoding='utf-8-sig'),re.M)) for p in (source.ROOT/directory).glob('*.tf'))
    check(count==len(facts['coverage']),'independent declaration count')
    check(files==build.package(case,pack)[0],'deterministic generation')
    check(not source.compose.engine.lint_model(json.loads(files['model.json'])),'canonical graph contract')
    allsettings={layout.setting_key(s) for s in facts['settings']}
    on_sheets={k for p in pages if p['kind']=='configuration' for k in p['settings']}
    check(allsettings==on_sheets,'all projected settings appear on configuration sheets')
    resources={r['address'] for r in facts['resources']}
    check(resources=={r for p in pages if p['kind']=='configuration' for r in p['resources']},'all catalog resources have configuration coverage')
    check(not any(r['address'] in resources for r in facts['coverage'] if r['status']=='conflicting'),'no conflict winner')
    check(not any(s['field']=='value' and s['resource'].startswith('azurerm_key_vault_secret.') for s in facts['settings']),'no secret values')
    check(not any(s['field']=='app_settings' for s in facts['settings']),'no raw app settings')
    check(not any(s['field'] in {'tenant_id','object_id','client_id','subscription_id'} and s['value']['state']=='literal' for s in facts['settings']),'no literal account identifiers')
    xml=ET.fromstring(files['architecture.drawio']);check(len(xml)==len(pages),'Draw.io sheet count')
    for page in pages:
        tree=ET.fromstring(files[page['id']+'.svg']);texts=' '.join(tree.itertext())
        check('INPUT DEFAULT' in texts,'value basis legend '+page['id'])
        check(set(page['resources'])<=resources,'sheet resource bindings '+page['id'])
        check(len(tree.findall('.//{http://www.w3.org/2000/svg}image'))==sum(i['kind']=='icon' for i in page['items']),'verified icon count '+page['id'])
        mx=next(d for d in xml if d.get('id')==page['id']);cells={c.get('id'):c for c in mx[0][0]}
        check(len(cells)==len(mx[0][0]),'unique cell IDs '+page['id'])
        for item in page['items']:
            if item['kind']=='text':check(item['y']<=page['height']-10 and 0<=item['x']<page['width'],'text bounds '+page['id']+'/'+item['id'])
            if item.get('setting'):check(item['setting'] in allsettings,'setting provenance '+page['id']+'/'+item['id'])
            if item.get('source'):
                path=source.ROOT/item['source']['path']
                check(path.is_file() and 0<item['source']['line']<=len(path.read_text(encoding='utf-8-sig').splitlines()),'source line '+page['id']+'/'+item['id'])
            if item['kind']=='edge':
                check(cells[item['id']].get('source') in cells and cells[item['id']].get('target') in cells,'editable edge endpoints '+page['id'])
                for evidence in item['proofs']:
                    check(any(evidence['field'] in b.attributes and evidence['target'] in b.attributes[evidence['field']].references and b.attributes[evidence['field']].source==evidence['source'] for b in source.reader.walk_blocks([blocks[evidence['owner']]])),'exact source connector '+page['id'])
    def setting(address,field):return next(s for s in facts['settings'] if s['resource']=='azurerm_'+address and s['field']==field)
    if case['id']=='container-apps-platform':
        check(setting('container_app.apps','revision_mode')['value'].get('value')=='Single','declared Single revision mode')
        check(setting('container_app.apps','target_port')['value'].get('value')==80,'declared ingress port 80')
        check('azurerm_log_analytics_workspace.main' not in resources,'duplicate workspace excluded')
    if case['id']=='virtual-desktop-platform':
        check(setting('virtual_desktop_application_group.main','type')['value'].get('value')=='Desktop','declared Desktop group type')
        check(not any(r['resourceType']=='azurerm_virtual_machine_extension' for r in facts['resources']),'no invented VM enrollment extension')
    if case['id']=='nat-egress-platform':
        check('azurerm_subnet.main' not in resources and 'azurerm_network_security_group.main' not in resources,'unresolved NAT/NSG targets remain absent')
        check(not any(e['from'] in {'nat','nsg'} and e['to']=='workload' or e['to'] in {'nat','nsg'} and e['from']=='workload' for p in pages for e in p['sourceEdges']),'no invented workload attachment')
    if case['id']=='foundry-agent-platform':
        check(not any(s['field']=='kind' and s['resource'].startswith('azurerm_machine_learning_workspace.') for s in facts['settings']),'no declared Foundry workspace kind')
        check(not any(e['from']=='azurerm_machine_learning_workspace.project' and e['to']=='azurerm_machine_learning_workspace.hub' for e in facts['relationships']),'no fabricated hub-project binding')
    if case['id']=='serverless-api-platform':
        check('azurerm_linux_function_app.main' in setting('api_management_api.main','service_url')['value']['references'],'declared APIM Function backend reference')
    for p in pages:
        if p['kind']!='topology':continue
        cards=[i for i in p['items'] if i.get('bindingKind')=='service']
        for edge in [i for i in p['items'] if i['kind']=='edge']:
            for first,last in zip(edge['points'],edge['points'][1:]):
                check(first[0]==last[0] or first[1]==last[1],'orthogonal connector '+p['id'])
                for card in cards:
                    if card['sceneId'] in {edge['fromKey'],edge['toKey']}:continue
                    l,t,r,b=card['x'],card['y'],card['x']+card['w'],card['y']+card['h']
                    hit=(first[0]==last[0] and l<first[0]<r and max(min(first[1],last[1]),t)<min(max(first[1],last[1]),b)) or (first[1]==last[1] and t<first[1]<b and max(min(first[0],last[0]),l)<min(max(first[0],last[0]),r))
                    check(not hit,'connector avoids unrelated card '+p['id'])
    original,manifest=source.reader.extract(source.ROOT,directory,'terraform');stale=copy.deepcopy(manifest);stale['files'][0]['sha256']='0'*64
    with patch.object(source.reader,'extract',return_value=(original,stale)):
        try:source.read(case);check(False,'stale source rejection')
        except ValueError:check(True,'stale source rejection')
    return {'case':case['id'],'checks':checks,'failures':failures,'declarations':count,'resources':len(resources),'settings':len(facts['settings']),'sheets':len(pages),'topologySheets':sum(p['kind']=='topology' for p in pages)}
