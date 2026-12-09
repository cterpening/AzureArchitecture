"""Compare the reader to pre-existing source-reviewed expectations; never change the oracle."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

p = argparse.ArgumentParser()
p.add_argument('--toolkit-root', required=True)
p.add_argument('--target-root', required=True)
p.add_argument('--icon-root', required=True, help='Absolute local Azure SVG library')
p.add_argument('--icon-map', required=True, help='Target-relative reviewed resource-type icon map')
p.add_argument('--out', help='New target-relative evaluation receipt; otherwise print only')
args = p.parse_args()
root = Path(args.target_root).resolve()
toolkit = Path(args.toolkit_root).resolve()
sys.path.insert(0, str(toolkit / 'scripts'))
import azure_iac as reader
import azure_iac_render as renderer
import diagram_tools as engine

icons = renderer.prepare_icons(args.icon_root, engine.read_json(renderer.architecture.relative_file(root, args.icon_map)))

evaluation = root / 'ADLC_Docs/architecture/azure-iac-diagram-evaluation/2026-10-24'
expected = json.loads((evaluation / 'expected-results.json').read_text(encoding='utf-8'))
snapshot = json.loads((evaluation / 'source-snapshot.json').read_text(encoding='utf-8'))
failures, results = [], []

def terraform_directory(starter):
    native = Path(starter) / 'terraform'
    return native.as_posix() if (root / native).is_dir() else starter

for item in snapshot['files']:
    path = Path(item['path'])
    if path.suffix == '.tf':
        path = Path(terraform_directory(path.parent.as_posix())) / path.name
    if not (root / path).is_file() or hashlib.sha256((root / path).read_bytes()).hexdigest() != item['sha256']:
        failures.append('Snapshot changed: ' + item['path'])

def base(address):
    return re.sub(r'\[[^\]]+\]', '', address)

def normalize(value):
    return re.sub(r'\s+', '', value).replace('${', '').replace('}', '')

for case in expected['cases']:
    checks = [0]
    start_failures = len(failures)
    def check(condition, label):
        checks[0] += 1
        if not condition:
            failures.append(case['id'] + ': ' + label)
    def literal(value, wanted, label):
        check(value is not None and value.get('state') == 'literal' and value.get('value') == wanted, label)
    def expression(value, wanted, label):
        check(value is not None and value.get('state') == 'expression' and normalize(value['display']) == normalize(wanted), label)
    directory = terraform_directory(case['root'])
    facts, manifest = reader.extract(root, directory, 'terraform')
    resources = {r['address']: r for r in facts['resources']}
    check(set(resources) == {r['address'] for r in case['resources']}, 'supported resource addresses')
    check(len(facts['coverage']) == case['inventory']['totalResourceDeclarations'], 'all declarations accounted for')
    actual_edges = {(e['kind'], e['from'], e['to']) for e in facts['relationships']}
    for edge in case['relationships']:
        check((edge['kind'], base(edge['from']), base(edge['to'])) in actual_edges, 'relationship ' + edge['id'])
    nsgs = {(r['address'], b['values']['name']['value']): b for r in facts['resources'] for b in r['blocks'] if b['kind'] == 'security_rule'}
    check(len(nsgs) == len(case['nsgRules']), 'NSG rule count')
    for rule in case['nsgRules']:
        block = nsgs.get((rule['nsg'], rule['name']))
        check(block is not None, 'NSG rule ' + rule['name'])
        if block is None:
            continue
        values = block['values']
        for field in ['priority', 'direction', 'access', 'protocol']:
            literal(values.get(field), rule[field], rule['name'] + '/' + field)
        for field in ['source', 'destination']:
            wanted = rule[field]
            value = values.get(field + '_address_prefix')
            (expression if isinstance(wanted, dict) else literal)(value, wanted['expression'] if isinstance(wanted, dict) else wanted, rule['name'] + '/' + field)
            wanted_ports = rule[field + 'Ports']
            value = values.get(field + '_port_ranges')
            if value is None:
                value = values.get(field + '_port_range')
                wanted_ports = wanted_ports[0] if len(wanted_ports) == 1 else wanted_ports
            literal(value, wanted_ports, rule['name'] + '/' + field + 'Ports')
    groups = {r['address']: r for r in facts['resources'] if r['resourceType'] == 'azurerm_firewall_policy_rule_collection_group'}
    for group in case['firewallRuleGroups']:
        actual = groups[group['address']]
        literal(actual['values'].get('name'), group['name'], 'rule group name')
        literal(actual['values'].get('priority'), group['priority'], 'rule group priority')
        expression(actual['values'].get('firewall_policy_id'), group['policy'] + '.id', 'rule group policy')
        check(len(actual['blocks']) == group['collectionCount'], 'collection count')
        check(sum(len(b['children']) for b in actual['blocks']) == group['ruleCount'], 'firewall rule count')
    collections = {b['values']['name']['value']: b for r in groups.values() for b in r['blocks']}
    check(len(collections) == len(case['firewallCollections']), 'exact collection count including absent NAT')
    fieldmap = {'destinationFqdns': 'destination_fqdns', 'destinationFqdnTags': 'destination_fqdn_tags',
                'destinationAddresses': 'destination_addresses', 'destinationPorts': 'destination_ports', 'sourceAddresses': 'source_addresses'}
    for collection in case['firewallCollections']:
        block = collections[collection['name']]
        check(block['kind'] == collection['kind'] + '_rule_collection', 'collection kind')
        for field in ['name', 'priority', 'action']:
            literal(block['values'].get(field), collection[field], 'collection ' + field)
        rules = {r['values']['name']['value']: r for r in block['children']}
        for rule in collection['rules']:
            actual = rules[rule['name']]
            for key, field in fieldmap.items():
                if key in rule:
                    literal(actual['values'].get(field), rule[key], rule['name'] + '/' + key)
            for key, field in [('sourceExpressions', 'source_addresses'), ('sourceExpression', 'source_addresses'), ('destinationExpressions', 'destination_addresses')]:
                if key in rule:
                    wanted = '[' + ', '.join(rule[key]) + ']' if isinstance(rule[key], list) else rule[key]
                    expression(actual['values'].get(field), wanted, rule['name'] + '/' + key)
            if rule['protocols'] and isinstance(rule['protocols'][0], dict):
                protocols = sorted((b['values']['type']['value'], str(b['values']['port']['value'])) for b in actual['children'])
                check(protocols == sorted((v['type'], str(v['port'])) for v in rule['protocols']), 'application protocols')
            else:
                literal(actual['values'].get('protocols'), rule['protocols'], 'network protocols')
    routes = {(r['address'], b['values']['name']['value']): b for r in facts['resources'] for b in r['blocks'] if b['kind'] == 'route'}
    check(len(routes) == len(case['routes']), 'route count')
    for route in case['routes']:
        values = routes[(route['table'], route['name'])]['values']
        for key, field in [('addressPrefix', 'address_prefix'), ('nextHopType', 'next_hop_type')]:
            if key in route:
                literal(values.get(field), route[key], route['name'] + '/' + key)
        for key, field in [('addressPrefixExpression', 'address_prefix'), ('nextHopExpression', 'next_hop_in_ip_address')]:
            if key in route:
                expression(values.get(field), route[key], route['name'] + '/' + key)
    for fact in case['facts']:
        if fact['subject'].startswith('local.'):
            value = next((r['value'] for r in facts['locals'] if r['name'] == fact['subject']), None)
            expression(value, fact['expression'], fact['id'])
            continue
        resource = resources[fact['subject']]
        for field, wanted in fact.get('values', {}).items():
            literal(resource['values'].get(field), wanted, fact['id'] + '/' + field)
        for field, wanted in fact.get('expressionFields', {}).items():
            expression(resource['values'].get(field), wanted, fact['id'] + '/' + field)
        if 'property' not in fact:
            continue
        prop = fact['property']
        value = resource['values'].get(prop)
        if '.' in prop:
            block, field = prop.split('.', 1)
            value = next(b['values'].get(field) for b in resource['blocks'] if b['kind'] == block)
        for dynamic in resource['dynamicBlocks']:
            if prop == dynamic['blockType']:
                value = dynamic['condition']
        if fact.get('present') is False:
            check(value is None, fact['id'])
        elif 'value' in fact:
            literal(value, fact['value'], fact['id'])
        elif 'expression' in fact:
            expression(value, fact['expression'], fact['id'])
    for default in case['defaults']:
        value = next((v['default'] for v in facts['defaults'] if v['name'] == default['variable']), None)
        if 'value' in default:
            literal(value, default['value'], 'default ' + default['variable'])
        else:
            check(value is not None and value['state'] == 'literal', 'structured default')
            if value:
                check([{k: v[k] for k in wanted} for v, wanted in zip(value['value'], default['selectedFields'])] == default['selectedFields'], 'selected default fields')
    for diagnostic in case.get('diagnostics', []):
        check(any(d['subject'] == diagnostic['subject'] and d['severity'] == 'error' for d in facts['diagnostics']), 'diagnostic ' + diagnostic['subject'])
    if case['id'] == 'secure-hybrid':
        check(not any(e['kind'] == 'firewall-policy-attachment' for e in facts['relationships']), 'no invented attachment')
    options = {'sourceDirectory': directory, 'engine': 'terraform', 'title': case['id'],
               'generatedAtUtc': '2026-10-24T12:00:00Z', 'referenceUrl': case['reference']['url'], 'allowDiagnosticDraft': True}
    files = renderer.build(root, options, icons=icons)
    replay = renderer.build(root, options, saved_composition=json.loads(files['composition.json']), saved_manifest=json.loads(files['source-manifest.json']), icons=icons)
    check(files == replay, 'byte-identical replay')
    check(not any(str(root).encode() in payload or str(toolkit).encode() in payload for payload in files.values()), 'no absolute author paths')
    results.append({'case': case['id'], 'checks': checks[0], 'failures': len(failures) - start_failures,
                    'resources': len(resources), 'relationships': len(facts['relationships']), 'disposition': facts['status'],
                    'sourceErrors': [d for d in facts['diagnostics'] if d['severity'] == 'error'],
                    'referenceAlignment': case['referenceAlignment'],
                    'requiredInputsOutsideNetworkProjection': [v['name'] for v in case['requiredInputsUnspecified'] if v['name'] not in {d['name'] for d in facts['defaults']}],
                    'htmlSvgDrawioGenerated': True, 'replayByteIdentical': files == replay})

held_back = []
for source, total, supported in [('networking/firewall-premium', 13, 8), ('networking/vpn-gateway', 8, 4)]:
    directory = terraform_directory(source)
    facts, manifest = reader.extract(root, directory, 'terraform')
    checks = {'declarationCount': len(facts['coverage']) == total, 'supportedCount': len(facts['resources']) == supported}
    if source.endswith('firewall-premium'):
        policy = next(r for r in facts['resources'] if r['resourceType'] == 'azurerm_firewall_policy')
        checks['premiumPolicy'] = policy['values']['sku']['value'] == 'Premium'
        checks['idpsAlert'] = policy['blocks'][0]['values']['mode']['value'] == 'Alert'
        checks['explicitAttachment'] = any(e['kind'] == 'firewall-policy-attachment' for e in facts['relationships'])
    else:
        checks['gatewayExplicitlyUnsupported'] = any(r['resourceType'] == 'azurerm_virtual_network_gateway' and r['status'] == 'unsupported' for r in facts['coverage'])
        subnet = next(r for r in facts['resources'] if r['resourceType'] == 'azurerm_subnet')
        checks['gatewaySubnetPrefix'] = subnet['values']['address_prefixes']['value'] == ['10.0.255.0/27']
    options = {'sourceDirectory': directory, 'engine': 'terraform', 'title': source.rsplit('/',1)[-1],
               'generatedAtUtc': '2026-10-24T12:00:00Z', 'referenceUrl': None, 'allowDiagnosticDraft': True}
    files = renderer.build(root, options, icons=icons)
    replay = renderer.build(root, options, saved_composition=json.loads(files['composition.json']), saved_manifest=json.loads(files['source-manifest.json']), icons=icons)
    checks['replay'] = files == replay
    for key, passed in checks.items():
        if not passed:
            failures.append(source + ': held-back ' + key)
    held_back.append({'sourceDirectory': directory, 'expectedBasis': 'Direct source review before running the adapter on these cases',
                      'checks': checks, 'sourceFiles': manifest['files'], 'status': facts['status'],
                      'coverageLimit': 'Network subset only; these are additional automated checks, not complete design or article acceptance.'})

report = {'format': 'azure-iac-runtime-evaluation', 'version': '1.0.0', 'runtimeVersion': renderer.architecture.VERSION,
          'oracleSha256': hashlib.sha256((evaluation / 'expected-results.json').read_bytes()).hexdigest(),
          'sourceSnapshotFilesChecked': len(snapshot['files']), 'cases': results, 'heldBackCases': held_back, 'failures': failures,
          'passed': not failures, 'providerValidation': 'not-run', 'cloudValidation': 'not-run',
          'engineCliValidation': 'not-run', 'visualReview': 'separate receipt',
          'note': 'The original zero-trust clean-source expectation is superseded by additional diagnosed source defects; its topology/rule oracle is unchanged.'}
if args.out:
    out = root / args.out
    if not out.resolve().is_relative_to(root / 'ADLC_Docs'):
        raise ValueError('Receipt must be target-owned beneath ADLC_Docs')
    engine.publish(out, report)
else:
    print(json.dumps(report, indent=2))
sys.exit(0 if report['passed'] else 1)
