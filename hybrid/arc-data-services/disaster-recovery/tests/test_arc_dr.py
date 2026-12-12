import json
from pathlib import Path
import sys
import unittest
from unittest.mock import patch
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import arc_dr as dr


class ControlPlane(unittest.TestCase):
    def setUp(self):
        self.t = json.loads((ROOT / "topology.example.json").read_text())
        self.primary, self.secondary = self.t["primary"], self.t["secondary"]
        self.calls = []
        self.resources = {}
        self.roles = ["PRIMARY", "SECONDARY"]
        self.marker = str(uuid4())
        self.committed = None
        self.userdbs = 0
        self.group = self.instance(self.primary) + "/failoverGroups/" + self.t["group"]
        for site in (self.primary, self.secondary):
            self.resources[site["customLocation"]] = {"properties": {
                "provisioningState": "Succeeded",
                "hostResourceId": site["customLocation"].replace("Microsoft.ExtendedLocation/customLocations", "Microsoft.Kubernetes/connectedClusters")}}
            self.resources[dr.arm_id(site, "dataControllers", site["controller"])] = {
                "extendedLocation": {"name": site["customLocation"]}, "properties": {"provisioningState": "Succeeded"}}
        for name, fn in (("get", self.get), ("az", self.az), ("ps", self.ps)):
            patcher = patch.object(dr, name, fn)
            patcher.start()
            self.addCleanup(patcher.stop)
        self.env = patch.dict("os.environ", {"AZDATA_PASSWORD": "fixture"})
        self.env.start()
        self.addCleanup(self.env.stop)

    def instance(self, site):
        return dr.arm_id(site, "sqlManagedInstances", site["instance"])

    def get(self, path, *, version=dr.API, optional=False):
        if path in self.resources:
            return self.resources[path]
        if optional:
            return None
        raise RuntimeError("unavailable " + path)

    def az(self, *args):
        self.calls.append(args)
        arg = lambda name: args[args.index(name) + 1]
        if args[:3] == ("sql", "mi-arc", "create"):
            site = next(s for s in (self.primary, self.secondary) if s["instance"] == arg("--name"))
            key = self.instance(site)
            self.assertEqual(arg("--custom-location"), site["customLocation"].rsplit("/", 1)[1])
            self.assertEqual(arg("--resource-group"), site["resourceGroup"])
            self.assertEqual(arg("--storage-class-backups"), site["backupClass"])
            self.assertEqual(arg("--tier"), "bc")
            self.assertEqual(arg("--cores-limit"), arg("--cores-request"))
            self.resources[key] = {"properties": {"provisioningState": "Succeeded", "licenseType": arg("--license-type"),
                                                   "k8sRaw": {"spec": {"replicas": int(arg("--replicas"))}}},
                                   "sku": {"tier": "BusinessCritical"}, "extendedLocation": {"name": site["customLocation"]}}
            self.resources[key + "/failoverGroups"] = {"value": []}
        elif args[:3] == ("sql", "instance-failover-group-arc", "create"):
            self.assertEqual(arg("--partner-mi"), self.secondary["instance"])
            self.assertEqual(arg("--partner-resource-group"), self.secondary["resourceGroup"])
            link = {"name": self.t["group"], "properties": {"partnerManagedInstanceId": self.instance(self.secondary)}}
            self.resources[self.group] = link
            self.resources[self.instance(self.primary) + "/failoverGroups"]["value"].append(link)
        else:
            self.assertEqual(args[:3], ("sql", "instance-failover-group-arc", "update"))
            self.assertEqual(arg("--role"), "secondary")
            self.assertEqual(arg("--mi"), self.primary["instance"])
            self.assertEqual(self.committed, self.marker)
            self.roles.reverse()

    def ps(self, script, *args):
        arg = lambda name: args[args.index(name) + 1]
        if "-CheckEmpty" in args:
            self.assertEqual(arg("-SqlEndpoint"), self.secondary["sqlEndpoint"])
            return {"userDatabases": self.userdbs}
        if script == "Get-GroupRole.ps1":
            site_index = 0 if arg("-SqlEndpoint") == self.primary["sqlEndpoint"] else 1
            return {"health": "HEALTHY", "group": arg("-Group"), "server": arg("-ExpectedServer"), "role": self.roles[site_index]}
        self.assertEqual(arg("-ClientEndpoint"), self.t["clientEndpoint"])
        if arg("-Phase") == "Commit":
            self.assertEqual(arg("-ExpectedServer"), self.primary["server"])
            self.committed = arg("-Marker")
        else:
            self.assertEqual(arg("-ExpectedServer"), self.secondary["server"])
            self.assertEqual(self.roles, ["SECONDARY", "PRIMARY"])
            self.assertEqual(arg("-Marker"), self.committed)
            return {"rows": 2}

    def pair(self):
        dr.validate(self.t)
        dr.sites(self.t)
        dr.create(self.t, "primary")
        dr.create(self.t, "secondary")

    def test_pair_join_switch_retry(self):
        self.pair()
        dr.join(self.t)
        self.assertEqual(dr.planned(self.t, self.marker, 5), {"rows": 2})
        self.assertEqual(dr.planned(self.t, self.marker, 5), {"rows": 2})
        self.assertEqual(len(self.calls), 4)

    def test_existing_instance_and_seeding_target(self):
        self.pair()
        with self.assertRaisesRegex(ValueError, "fresh name"):
            dr.create(self.t, "secondary")
        self.userdbs = 1
        with self.assertRaisesRegex(ValueError, "databases"):
            dr.join(self.t)
        self.userdbs = 0
        self.resources[self.instance(self.secondary)]["properties"]["licenseType"] = "LicenseIncluded"
        with self.assertRaisesRegex(ValueError, "license"):
            dr.join(self.t)
        self.assertEqual(len(self.calls), 2)

    def test_same_backing_cluster_and_duplicate_server(self):
        self.resources[self.secondary["customLocation"]] = self.resources[self.primary["customLocation"]]
        with self.assertRaisesRegex(ValueError, "one cluster"):
            dr.sites(self.t)
        self.secondary["server"] = self.primary["server"]
        with self.assertRaisesRegex(ValueError, "distinct"):
            dr.validate(self.t)
        self.assertFalse(self.calls)

    def test_partial_group_or_unexpected_partner(self):
        self.pair()
        self.resources[self.instance(self.secondary) + "/failoverGroups"]["value"].append({"name": "other"})
        with self.assertRaisesRegex(ValueError, "partially"):
            dr.join(self.t)
        self.resources[self.instance(self.secondary) + "/failoverGroups"]["value"].clear()
        dr.join(self.t)
        self.resources[self.group]["properties"]["partnerManagedInstanceId"] = self.instance(self.primary)
        with self.assertRaisesRegex(ValueError, "partner"):
            dr.planned(self.t, self.marker, 5)
        self.assertEqual(len(self.calls), 3)

    def test_unhealthy_or_two_primary(self):
        self.pair()
        dr.join(self.t)
        self.roles = ["PRIMARY", "PRIMARY"]
        with self.assertRaisesRegex(ValueError, "ambiguous"):
            dr.planned(self.t, self.marker, 5)
        with patch.object(dr, "ps", return_value={"health": "NOT_HEALTHY"}):
            with self.assertRaisesRegex(ValueError, "Unhealthy"):
                dr.planned(self.t, self.marker, 5)
        self.assertEqual(len(self.calls), 3)

    def test_unsupported_primary_license(self):
        self.t["primaryLicense"] = "DisasterRecovery"
        with self.assertRaisesRegex(ValueError, "billable"):
            dr.validate(self.t)
        self.assertFalse(self.calls)


if __name__ == "__main__":
    unittest.main()
