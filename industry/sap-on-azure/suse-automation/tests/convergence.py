"""Build the selected Azure inventory, then run isolated real Salt guests for each tier."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from copy import deepcopy
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT))
from bundle import bundle, bundle_digest
from inventory import discover, inventory, profile, vm_id


def fixtures(p):
    exports = []
    names = {"hana":"hanaqas","ascs":"ascsqas","pas":"pasqas","ers":"ersqas","hana-secondary":"hanadr"}
    for i,h in enumerate(p["hosts"]):
        vm = vm_id(p,h["vm"])
        nic = vm.split("/providers/")[0] + "/providers/Microsoft.Network/networkInterfaces/nic-" + h["vm"]
        exports.append({"vm":{"id":vm,"vmId":f"cccccccc-cccc-cccc-cccc-{i+1:012d}","location":p["region"],"provisioningState":"Succeeded",
                              "instanceView":{"statuses":[{"code":"ProvisioningState/succeeded"},{"code":"PowerState/running"}]},
                              "storageProfile":{"osDisk":{"osType":"Linux"},"imageReference":dict(p["image"],exactVersion="15.5.20261201")},
                              "osProfile":{"computerName":names[h["role"]]},
                              "networkProfile":{"networkInterfaces":[{"id":nic}]}},
                        "nic":{"id":nic,"virtualMachine":{"id":vm},
                               "ipConfigurations":[{"privateIPAddress":f"10.1.1.{i+4}"}]}})
    return exports


def rejects(function):
    try:
        function()
    except (KeyError, ValueError, FileExistsError, subprocess.CalledProcessError):
        return
    raise AssertionError("Unexpected acceptance")


def start(host, directory, image, bundle_name="bundle", trial="guest_trial.py"):
    volumes = {"pilot":ROOT,"bundle":directory/bundle_name,"sapmedia":directory/"media"}
    cmd = ["docker","run","--rm","--network","none","--hostname",host]
    for dest,path in volumes.items():
        cmd += ["--mount",f"type=bind,source={path.resolve()},target=/{dest},readonly"]
    subprocess.run([*cmd,image,"python","/pilot/tests/"+trial],check=True,timeout=260)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("repositories",type=Path)
    ap.add_argument("--image",default="local-sap-salt-pilot:3008.6")
    args = ap.parse_args()
    with TemporaryDirectory() as temp:
        directory = Path(temp)
        p = json.loads((ROOT/"profile.example.json").read_text())
        for filename in p["media"]:
            file = directory/"media"/filename
            file.parent.mkdir(parents=True,exist_ok=True)
            file.write_bytes(("synthetic:"+filename).encode())
            p["media"][filename] = sha256(file.read_bytes()).hexdigest()
        config = profile(p)
        exports = fixtures(p)
        lookup = {item["vm"]["id"]:("vm","get-instance-view",item["vm"]) for item in exports}
        lookup.update({item["nic"]["id"]:("network","nic","show",item["nic"]) for item in exports})
        def az_get(*args):
            entry = lookup[args[-1]]
            assert args[:-1] == (*entry[:-1],"--ids")
            return entry[-1]
        with patch("inventory.run_az",side_effect=az_get):
            assert discover(config) == exports
        inv = inventory(config,list(reversed(exports)))
        bad = deepcopy(exports)
        bad[0]["vm"]["storageProfile"]["imageReference"]["publisher"] = "other"
        rejects(lambda: inventory(config,bad))
        bad = deepcopy(exports)
        bad[0]["nic"]["virtualMachine"]["id"] = bad[1]["vm"]["id"]
        rejects(lambda: inventory(config,bad))
        rejects(lambda: inventory(config, exports[1:]))
        for statuses in ([], [{"code":"PowerState/deallocated"}], [{"code":"PowerState/stopped"}],
                         [{"code":"PowerState/running"},{"code":"PowerState/deallocating"}]):
            bad = deepcopy(exports)
            bad[0]["vm"]["instanceView"]["statuses"] = statuses
            rejects(lambda: inventory(config,bad))
        bad = deepcopy(config)
        bad["media"]["../escape"] = "a"*64
        rejects(lambda: profile(bad))
        ha = deepcopy(config)
        ha["ha"] = True
        rejects(lambda: profile(ha))
        ha["hosts"].extend([dict(vm="vm-hana-qas-1-dev",role="hana-secondary",instance="10"),
                            dict(vm="vm-ascs-qas-1-dev",role="ers",instance="20")])
        ha_inventory = inventory(profile(ha),fixtures(ha))
        assert len(ha_inventory["hosts"]) == 5
        bundle(ha_inventory,args.repositories,directory/"ha-bundle")
        bundle(inv,args.repositories,directory/"bundle")
        digest = bundle_digest(directory/"bundle")
        assert len(digest) == 64 and (directory/"bundle"/"states"/"_states"/"hanamod.py").is_file()
        extra_file = directory/"bundle"/"states"/"tamper.sls"
        extra_file.write_text("unexpected: {}")
        assert bundle_digest(directory/"bundle") != digest
        extra_file.unlink()
        rejects(lambda: bundle(inv,args.repositories,directory/"bundle"))
        rejects(lambda: bundle(inv,directory/"missing",directory/"invalid"))
        assert not (directory/"invalid").exists()
        with ThreadPoolExecutor(max_workers=3) as pool:
            list(pool.map(lambda h:start(h,directory,args.image), inv["hosts"]))
            hana_pair = [h for h,n in ha_inventory["hosts"].items() if n["role"] in ("hana","hana-secondary")]
            list(pool.map(lambda h:start(h,directory,args.image,"ha-bundle","ha_trial.py"), hana_pair))
    print("Three-tier Salt convergence, native NetWeaver directories, both HANA replication roles and Azure power checks passed.")
