"""Validate this reviewed five-case pilot independently of publication."""
import argparse
import copy
import json
from pathlib import Path
import xml.etree.ElementTree as ET
import compose
import recipes

def crosses(first,last,rect):
    x,y,w,h=rect
    return ((first[0]==last[0] and x<first[0]<x+w and max(min(first[1],last[1]),y)<min(max(first[1],last[1]),y+h)) or
            (first[1]==last[1] and y<first[1]<y+h and max(min(first[0],last[0]),x)<min(max(first[0],last[0]),x+w)))

def validate(root,toolkit,icons):
    results=[]
    for case in json.loads((compose.HERE/'cases.json').read_text()):
        failures=[];checks=0
        def check(value,label):
            nonlocal checks
            checks+=1
            if not value: failures.append(label)
        files=compose.build(root,toolkit,case,icons)
        second=compose.build(root,toolkit,case,icons)
        check(files==second,'deterministic clean rebuild')
        facts=json.loads(files['facts.json']);rows={r['address']:r for r in facts['resources']}
        scenes=json.loads(files['composition.json'])['scenes']
        _,_,blocks=compose.catalog(root,case)
        check(len(facts['coverage'])=={'zero-trust-firewall':41,'hub-spoke':24,'secure-hybrid':41,'aks-secure-baseline':23,'ai-chat-baseline':78}[case['id']],'independently counted declaration ledger')
        check(not compose.engine.lint_model(json.loads(files['model.json'])),'canonical model contract')
        check(all(set(i['refs'])<=rows.keys() for s in scenes for i in s['items']),'all presentation resources exist')
        mx=ET.fromstring(files['architecture.drawio'])
        check(len(mx)==len(scenes),'one Draw.io sheet per view')
        coverage=json.loads(files['coverage.json'])['views']
        for scene,coverage_view in zip(scenes,coverage):
            items={i['id']:i for i in scene['items']}
            selected=set(coverage_view['selectedResources']);omitted=set(coverage_view['omittedResources'])
            check(not selected&omitted and selected|omitted==rows.keys(),'complete view coverage '+scene['id'])
            svg=ET.fromstring(files[scene['id']+'.svg'])
            check(len(svg.findall('.//{http://www.w3.org/2000/svg}image'))==sum(bool(i['icon']) for i in items.values()),'every visible resource has an icon '+scene['id'])
            visible=' '.join(' '.join(svg.itertext()).split())
            check(all(' '.join(e['label'].split()) in visible for e in scene['edges']),'standalone SVG includes relationship key '+scene['id'])
            check(scene['status'].replace('-',' ').upper() in visible,'standalone SVG includes source status '+scene['id'])
            page=next(p for p in mx if p.get('id')==scene['id']);cells={c.get('id'):c for c in page[0][0]}
            check(len(cells)==len(page[0][0]),'unique editable cell IDs '+scene['id'])
            for item in items.values():
                cell=cells[item['id']]
                check(json.loads(cell.get('adlcRefs'))==item['refs'],'Draw.io source bindings '+item['id'])
                if item['parent'] and items[item['parent']]['kind']=='boundary':
                    parent=items[item['parent']]; parent_resource=parent['refs'][0]
                    for ref in item['refs']:
                        if rows[ref]['resourceType']=='azurerm_subnet' and rows[parent_resource]['resourceType']=='azurerm_virtual_network':
                            candidates=[v for n in compose.reader.walk_blocks([blocks[ref]]) for k,v in n.attributes.items() if k=='virtual_network_name']
                            check(any(parent_resource in v.references for v in candidates),'evidenced subnet containment '+ref)
                    if item['kind']=='symbol' and rows[parent_resource]['resourceType']=='azurerm_subnet':
                        candidates=[v for n in compose.reader.walk_blocks([blocks[item['refs'][0]]]) for k,v in n.attributes.items() if k in {'subnet_id','vnet_subnet_id'}]
                        check(any(parent_resource in v.references for v in candidates),'evidenced resource subnet reference '+item['id'])
            for edge in scene['edges']:
                c=cells[edge['id']]
                check(c.get('source')==edge['from'] and c.get('target')==edge['to'],'editable endpoints '+edge['id'])
                check(bool(edge['evidence']),'connector source evidence '+edge['id'])
                for record in edge['evidence']:
                    candidates=[v for n in compose.reader.walk_blocks([blocks[record['owner']]]) for k,v in n.attributes.items() if k==record['field']]
                    check(any(record['target'] in v.references for v in candidates),'connector reference '+edge['id'])
                check(not any(crosses(first,last,item['rect']) for first,last in zip(edge['points'],edge['points'][1:]) for item in items.values() if item['kind']=='symbol' and item['id'] not in {edge['from'],edge['to']}),'connector avoids unrelated symbols '+edge['id'])
            badges=[e['badge'] for e in scene['edges']]
            check(all(abs(x-u)>=30 or abs(y-v)>=30 for i,(x,y) in enumerate(badges) for u,v in badges[i+1:]),'distinct connector badges '+scene['id'])
        if case['id'] in {'zero-trust-firewall','hub-spoke','secure-hybrid'}:
            old=root/'ADLC_Docs/diagrams/architecture'/case['id']/'v2/facts.json'
            if old.exists():
                previous=json.loads(old.read_text())
                check(all(rows[r['address']]==r for r in previous['resources']),'previous independently evaluated network facts unchanged')
        if case['id']=='secure-hybrid':
            check('firewall_policy_id' not in blocks['azurerm_firewall.main'].attributes,'unattached policy remains unattached')
            check(not any(e['owner']=='azurerm_firewall.main' and e['field']=='firewall_policy_id' for s in scenes for edge in s['edges'] for e in edge['evidence']),'no invented policy attachment')
        if case['id']=='aks-secure-baseline':
            cluster=blocks['azurerm_kubernetes_cluster.main']
            check(cluster.attributes['private_cluster_enabled'].value is True,'private cluster declaration')
            check(not any(r.startswith('azurerm_private_endpoint.') for r in rows),'ACR private endpoint gap')
            check('oidc_issuer_enabled' not in cluster.attributes and 'workload_identity_enabled' not in cluster.attributes,'README workload-identity claim is not code evidence')
            check(not any(r.startswith('kubernetes_') for r in rows),'no invented Kubernetes workloads')
            pool=next(n for n in cluster.children if n.kind=='default_node_pool')
            check(pool.attributes['zones'].value==['1','2','3'] and pool.attributes['os_disk_size_gb'].value==128,'pool settings')
        if case['id']=='ai-chat-baseline':
            defaults={d['name']:d['default'] for d in facts['defaults']}
            check(defaults['enable_private_endpoints']['value'] is False and defaults['enable_content_safety']['value'] is False,'optional network and safety defaults')
            check(sum(r.startswith('azurerm_private_endpoint.') for r in rows)==7,'seven private endpoint declarations')
            check(sum(r.startswith('azurerm_private_dns_zone.') for r in rows)==7,'seven private DNS zones')
            check(sum(r.startswith('azurerm_cognitive_deployment.') for r in rows)==2,'two cognitive deployments')
            check(not any('foundry' in r or 'ai_project' in r for r in rows),'no fabricated Foundry resources')
            check(all('value' not in r['values'] for r in rows.values() if r['resourceType']=='azurerm_key_vault_secret'),'secret values excluded')
            check('app_settings' not in rows['azurerm_linux_web_app.main']['values'],'raw app settings excluded')
        broken=copy.deepcopy(blocks)
        first=next(e['evidence'][0] for s in scenes for e in s['edges'])
        for n in compose.reader.walk_blocks([broken[first['owner']]]):
            for key,attr in n.attributes.items():
                if key==first['field']: attr.references=[]
        try:
            recipes.proof(broken,first['owner'].removeprefix('azurerm_'),first['field'],first['target'].removeprefix('azurerm_'))
            check(False,'changed reference must reject curated connector')
        except ValueError: check(True,'changed reference rejects curated connector')
        for name,digest in json.loads(files['validation-summary.json'])['files'].items():
            check(compose.digest(files[name])==digest,'bundle hash '+name)
        results.append({'case':case['id'],'checks':checks,'failures':failures,'declarations':len(facts['coverage']),'cataloguedResources':len(rows),'sourceStatus':facts['status'],'views':len(scenes)})
    return {'format':'composed-azure-pilot-validation','version':'1.0.0','reviewedOn':'2026-10-24','cases':results,'passed':not any(r['failures'] for r in results),
            'scope':'Target-owned source-bound pilot; no claim of general AKS/AI extraction support. Browser/visual checks have a separate receipt.'}

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--target-root',required=True);p.add_argument('--toolkit-root',required=True);p.add_argument('--icon-root',required=True);p.add_argument('--out')
    args=p.parse_args();root=Path(args.target_root).resolve();toolkit=Path(args.toolkit_root).resolve();compose.boot(toolkit)
    icons=compose.runtime.prepare_icons(args.icon_root,json.loads((compose.HERE/'icons.json').read_text()))
    result=validate(root,toolkit,icons)
    if args.out:
        out=compose.engine.contained(root,args.out,output=True)
        if not out.is_relative_to(root/'ADLC_Docs'): raise ValueError('Target ADLC_Docs receipt required')
        print('Planned output: '+str(out),flush=True)
        compose.engine.publish_bytes(out,compose.jb(result))
    print(json.dumps(result,indent=2))
    raise SystemExit(0 if result['passed'] else 1)
