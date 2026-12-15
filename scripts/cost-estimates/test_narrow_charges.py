"""Check enabled capacity against the declarations in the starter deployments."""

import unittest

import batch
import inventory
import narrow_charges
import sizing


def resource(case, kind):
    folder = case + "/terraform"
    resources, _, _, _ = inventory.extract(case, folder, inventory.parse(folder))
    (item,) = [r for r in resources if r["type"] == "azurerm_" + kind]
    return item


def changed(item, **attrs):
    return dict(item, attrs={**item["attrs"], **attrs})


class NarrowChargeTests(unittest.TestCase):
    def assert_unpriced(self, item):
        self.assertIsNone(narrow_charges.map_resource(item, [item]))

    def assert_meter(self, item, expected, quantity):
        ((service, fields, basis, note),), issues = batch.mapping(item, [item])
        self.assertEqual((service, fields, basis), (expected, {"Quantity": quantity}, "capacity"))
        self.assertTrue(issues)
        row = dict(ServiceId=service, Notes="Capacity. " + note, **fields)
        for size in sizing.FACTORS:
            self.assertEqual(sizing.resized(row, size), row)

    def test_spring_charges_services_once_even_with_two_replicas(self):
        for case, tier in (("azure-spring-apps", "Basic"), ("azure-spring-apps-v2", "Standard")):
            item = resource("compute/" + case, "spring_cloud_service")
            self.assert_meter(item, "Starter_Spring" + tier, 730)
            self.assert_meter(dict(item, count=2), "Starter_Spring" + tier, 1460)
            for sku in ("E0", "S1", None, {}, "${var.sku_name}"):
                self.assert_unpriced(changed(item, sku_name=sku))
            self.assert_unpriced(dict(item, count=0))
            self.assert_unpriced(dict(item, region="westus2"))
            self.assert_unpriced(changed(item, dynamic=[]))
        for kind in ("spring_cloud_java_deployment", "spring_cloud_app"):
            self.assert_unpriced(resource("compute/azure-spring-apps-v2", kind))

    def test_open_shift_uses_three_control_nodes_and_declared_workers(self):
        item = resource("compute/azure-red-hat-openshift", "redhat_openshift_cluster")
        profile = item["attrs"]["worker_profile"][0]
        self.assertEqual(profile["node_count"], 3)
        self.assertEqual(profile["disk_size_gb"], 128)
        baseline, _ = batch.mapping(item, [item])
        self.assertEqual(baseline[2][:3], ("Starter_DiskP30LRS", {"Quantity": 3}, "capacity"))
        varied = changed(item, worker_profile=[dict(profile, node_count=5)])
        rows, gaps = batch.mapping(dict(varied, count=2), [varied])
        self.assertEqual(len(rows), 3)
        self.assertEqual(rows[2][:3], ("Starter_DiskP30LRS", {"Quantity": 6}, "capacity"))
        for row, size, count in zip(rows[:2], ("Standard_D8s_v3", "Standard_D4s_v3"), (6, 10)):
            self.assertEqual(row[0], "Compute_VM")
            self.assertEqual(
                row[1],
                {
                    "SkuOrTier": size,
                    "OperatingSystem": "Linux",
                    "InstanceCount": count,
                    "HoursPerMonth": 730,
                },
            )
        self.assertIn("worker licenses", " ".join(gaps))
        self.assertIn("worker disks", " ".join(gaps))
        self.assert_unpriced(changed(item, main_profile=[]))
        for n in (None, True, 2, 3.5, 51):
            self.assert_unpriced(changed(item, worker_profile=[dict(profile, node_count=n)]))

    def test_developer_explorer_is_one_linux_vm_without_markup(self):
        item = resource("data/azure-data-explorer", "kusto_cluster")
        ((service, fields, _, _),), _ = batch.mapping(item, [item])
        self.assertEqual(service, "Compute_VM")
        self.assertEqual(
            fields,
            {
                "SkuOrTier": "Standard_D11_v2",
                "OperatingSystem": "Linux",
                "InstanceCount": 1,
                "HoursPerMonth": 730,
            },
        )
        sku = item["attrs"]["sku"][0]
        for bad in (dict(sku, name="Standard_D11_v2"), dict(sku, capacity=2)):
            self.assert_unpriced(changed(item, sku=[bad]))

    def test_av36_management_cluster_host_hours(self):
        item = resource("hybrid/azure-vmware-solution", "vmware_private_cloud")
        self.assert_meter(item, "Starter_AV36", 2190)
        self.assert_meter(dict(item, count=2), "Starter_AV36", 4380)
        self.assert_unpriced(changed(item, sku_name="av36p"))
        for n in (None, 0, -1, 1.5, True):
            self.assert_unpriced(dict(item, count=n))
            self.assert_unpriced(changed(item, management_cluster=[{"size": n}]))
        for region in (None, "usgovvirginia"):
            self.assert_unpriced(dict(item, region=region))

    def test_five_minute_rule_fee_follows_frequency_and_enabled_state(self):
        for case, window in (
            ("azure-monitor-baseline", "PT15M"),
            ("monitor-alerts-action-groups", "PT5M"),
        ):
            item = resource("devops/" + case, "monitor_scheduled_query_rules_alert_v2")
            self.assertEqual(item["attrs"]["window_duration"], window)
            self.assert_meter(item, "Starter_LogAlert5m", 1)
            self.assert_unpriced(changed(item, evaluation_frequency="PT15M"))
            self.assert_unpriced(changed(item, enabled=False))
            self.assert_unpriced(changed(item, enabled=None))
            self.assert_unpriced(changed(item, criteria=[]))

    def test_policy_analytics_needs_an_enabled_insights_block(self):
        for case in ("networking/azure-firewall-manager", "security/zero-trust-access"):
            item = resource(case, "firewall_policy")
            self.assert_meter(item, "Starter_PolicyAnalytics", 730)
            block = item["attrs"]["dynamic"][0]["insights"]
            for active in (None, [], [1, 2]):
                self.assert_unpriced(
                    changed(item, dynamic=[{"insights": dict(block, for_each=active)}])
                )
            disabled = dict(block, content=[{"enabled": False}])
            self.assert_unpriced(changed(item, dynamic=[{"insights": disabled}]))
        self.assert_unpriced(resource("networking/firewall-premium", "firewall_policy"))


if __name__ == "__main__":
    unittest.main()
