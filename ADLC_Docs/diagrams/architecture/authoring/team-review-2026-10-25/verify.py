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
    if case['id']=='zero-trust-firewall':
        plural_ports=[s for s in facts['settings'] if s['field']=='destination_port_ranges']
        matrix_settings={k for p in pages if p['id'].startswith('rules-') for k in p['settings']}
        check(bool(plural_ports),'plural destination-port fixture present')
        check(all(layout.setting_key(s) in matrix_settings for s in plural_ports),'NSG matrices include plural destination ports')
    if case['id']=='gaming-platform':
        def value(address,field):return next(s['value'].get('value') for s in facts['settings'] if s['resource']=='azurerm_'+address and s['field']==field)
        check(value('cosmosdb_sql_container.game_sessions','default_ttl')==86400,'game-session TTL from source')
        check(value('cosmosdb_sql_container.players','partition_key_path')=='/playerId','player partition key')
        check(value('network_security_rule.data_deny_internet_inbound','priority')==4096,'NSG rule priority')
        check(value('kubernetes_cluster.main','node_count')==2,'system-pool declared nodes')
    if case['id']=='synapse-platform':check(any(i.get('icon')=='azurerm_synapse_spark_pool' for p in pages for i in p['items']),'approved Spark icon displayed')
    original,manifest=source.reader.extract(source.ROOT,directory,'terraform');stale=copy.deepcopy(manifest);stale['files'][0]['sha256']='0'*64
    with patch.object(source.reader,'extract',return_value=(original,stale)):
        try:source.read(case);check(False,'stale source rejection')
        except ValueError:check(True,'stale source rejection')
    return {'case':case['id'],'checks':checks,'failures':failures,'declarations':count,'resources':len(resources),'settings':len(facts['settings']),'sheets':len(pages),'topologySheets':sum(p['kind']=='topology' for p in pages)}
