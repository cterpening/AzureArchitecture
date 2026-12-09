"""Build the sample and evaluate the normal and temporary NFS export rules."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def command(cli, *args):
    proc = subprocess.run([cli, *map(str, args)], capture_output=True, text=True)
    if proc.returncode or proc.stderr.strip():
        raise RuntimeError(proc.stderr or proc.stdout)
    return proc.stdout


def validate(cli):
    template = json.loads(command(cli, 'build', ROOT / 'bicep/main.bicep', '--stdout'))
    compiled = json.loads(command(cli, 'build-params', ROOT / 'bicep/example.bicepparam', '--stdout'))
    sample = json.loads(compiled['parametersJson'])['parameters']
    assert template['parameters']['mysqlAdminPassword']['type'] == 'securestring'
    assert sample['mysqlAdminPassword']['reference']['secretName'] == 'mysql-bootstrap-password'
    args = ['--mode', 'overwrite', '--resource-group', 'rg-site', '--location', 'eastus',
            '--subscription-id', '00000000-0000-0000-0000-000000000001']
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        (work / 'bicep').mkdir()
        shutil.copy(ROOT / 'bootstrap.sh', work)
        shutil.copy(ROOT / 'bicep/main.bicep', work / 'bicep')
        source = (ROOT / 'bicep/example.bicepparam').read_text()
        # A disposable value allows the snapshot to run without Key Vault.
        source = '\n'.join(line if not line.startswith('param mysqlAdminPassword') else
                           "param mysqlAdminPassword = 'local-mock-only'" for line in source.splitlines())
        case = work / 'bicep/case.bicepparam'
        workspace = '/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-site/providers/Microsoft.OperationalInsights/workspaces/learning'
        for host, export in [('', False), ('10.11.1.14/32', False), ('10.11.1.0/24', False), ('', True)]:
            inputs = source + f"\nparam bootstrapHostCidr = '{host}'\n"
            if export:
                inputs += f"param logAnalyticsWorkspaceId = '{workspace}'\n"
                inputs += "param tags = { Owner: 'learning-team', CostCenter: 'training', RegionGroup: 'primary' }\n"
            case.write_text(inputs)
            if host.endswith('/24'):
                result = subprocess.run([cli, 'snapshot', str(case), *args], capture_output=True, text=True)
                assert result.returncode and 'Bootstrap root requires' in result.stderr + result.stdout
                continue
            command(cli, 'snapshot', case, *args)
            data = json.loads(case.with_suffix('.snapshot.json').read_text(encoding='utf-8-sig'))
            assert not data['diagnostics'], data['diagnostics']
            resources = {r['type'].split('/')[-1]: r for r in data['predictedResources']}
            labels = {'Environment': 'dev', 'Workload': 'Moodle', 'ManagedBy': 'Bicep', 'Owner': 'unassigned',
                      'CostCenter': 'unassigned', 'DataClassification': 'Unclassified'}
            if export:
                labels.update(Owner='learning-team', CostCenter='training', RegionGroup='primary')
            for resource_type in ('flexibleServers', 'netAppAccounts', 'capacityPools', 'volumes', 'virtualMachineScaleSets'):
                assert resources[resource_type]['tags'] == labels
            assert ('diagnosticSettings' in resources) == export
            if export:
                diagnostic = resources['diagnosticSettings']
                assert diagnostic['id'].lower().startswith(resources['flexibleServers']['id'].lower() + '/providers/')
                assert diagnostic['properties'] == {'workspaceId': workspace, 'metrics': [{'category': 'AllMetrics', 'enabled': True}]}
            volume = resources['volumes']['properties']
            assert volume['protocolTypes'] == ['NFSv4.1'] and volume['usageThreshold'] == 100 * 1024**3
            assert resources['capacityPools']['properties']['size'] == 4 * 1024**4
            rules = volume['exportPolicy']['rules']
            assert len(rules) == (2 if host else 1)
            assert rules[-1]['allowedClients'] == '10.11.1.0/24' and rules[-1]['unixReadWrite'] and not rules[-1]['hasRootAccess']
            if host:
                assert rules[0]['allowedClients'] == host and rules[0]['hasRootAccess'] and rules[0]['ruleIndex'] == 1
            mysql = resources['flexibleServers']['properties']
            assert mysql['version'] == '8.4' and mysql['network']['publicNetworkAccess'] == 'Disabled'
            assert mysql['network']['delegatedSubnetResourceId'] == sample['mysqlSubnetId']['value']
            assert resources['databases']['properties']['collation'] == 'utf8mb4_unicode_ci'
            web = resources['virtualMachineScaleSets']
            assert web['sku']['capacity'] == 2 and web['identity']['type'] == 'UserAssigned'
            vm = web['properties']['virtualMachineProfile']
            boot = vm['osProfile']['customData']
            assert 'RequiresMountsFor=/srv/moodledata' in boot and 'moodle_db_password' in boot
            assert 'local-mock-only' not in boot
            ip = vm['networkProfile']['networkInterfaceConfigurations'][0]['properties']['ipConfigurations'][0]['properties']
            assert 'publicIPAddressConfiguration' not in ip and ip['applicationGatewayBackendAddressPools'] == [{'id': sample['gatewayBackendPoolId']['value']}]
    print('Compiled template and example. Verified default, bootstrap and tagged metrics-export snapshots, and rejection of broad bootstrap access.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--bicep', default='bicep')
    validate(parser.parse_args().bicep)
