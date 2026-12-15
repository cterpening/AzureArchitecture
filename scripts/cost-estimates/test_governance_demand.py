"""Check quantity comparisons against all Terraform files in their deployment roots."""

import json
import unittest
from collections import defaultdict

import governance_demand as demand
import inventory


def decoded(expr):
    return json.loads(expr.removeprefix("${jsonencode(").removesuffix(")}"))


class GovernanceDemandTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.rows = defaultdict(list)
        for row in demand.scenarios():
            cls.rows[row["path"].split("/")[1]].append(row)
        cls.docs = {
            k: inventory.parse(rows[0]["path"] + "/terraform") for k, rows in cls.rows.items()
        }

    def resources(self, case, kind):
        return {
            name: attrs
            for d in self.docs[case].values()
            for b in d.get("resource", [])
            for name, attrs in b.get("azurerm_" + kind, {}).items()
        }

    def default(self, case, key):
        (value,) = [
            v[key]["default"]
            for d in self.docs[case].values()
            for v in d.get("variable", [])
            if key in v
        ]
        return value

    def test_all_quantity_levels_and_sources(self):
        expected = {
            "azure-advisor": [10, 100],
            "azure-blueprints": [2, 20],
            "azure-lighthouse": [4, 40],
            "azure-policy-initiatives": [0, 5, 50],
            "azure-tags-governance": [0, 10, 100],
            "cost-management": [1, 2],
            "management-groups": [4, 40],
            "policy-exemptions": [20, 200],
            "resource-graph": [3, 72],
            "sovereign-landing-zone": [0, 1, 10],
            "azure-key-vault-advanced": [0, 24, 720],
            "defender-for-cloud": [6, 60],
            "entra-external-id": [1000, 30000],
            "key-vault-managed-hsm": [0, 1, 730],
            "managed-identity-federation": [86400, 864000],
            "microsoft-defender-for-cloud": [2, 20],
            "pim-conditional-access": [2, 20],
            "policy-governance-landing-zone": [13, 130],
        }
        self.assertEqual(
            {k: [r["quantity"] for r in rows] for k, rows in self.rows.items()}, expected
        )
        for rows in self.rows.values():
            self.assertEqual(len({(r["driver"], r["scenario"]) for r in rows}), len(rows))
            for r in rows:
                self.assertTrue(r["source"].startswith(r["path"] + "/"))
                self.assertTrue((inventory.ROOT / r["source"]).is_file())
                self.assertNotIn("usd", r)

    def test_advisor_category_and_budget_thresholds(self):
        advisor = self.resources("azure-advisor", "monitor_activity_log_alert")["advisor"]
        self.assertTrue(advisor["enabled"])
        self.assertEqual(advisor["criteria"], [{"category": "Recommendation"}])
        self.assertEqual(
            advisor["action"], [{"action_group_id": "${azurerm_monitor_action_group.advisor.id}"}]
        )
        case = "cost-management"
        budget = self.resources(case, "consumption_budget_resource_group")["monthly"]
        self.assertEqual(
            (budget["time_grain"], budget["amount"]), ("Monthly", "${var.monthly_budget_amount}")
        )
        self.assertEqual(self.default(case, "monthly_budget_amount"), 1000)
        self.assertEqual(
            {
                n["threshold_type"]: n["threshold"]
                for n in budget["notification"]
                if n["enabled"] and n["operator"] == "GreaterThan"
            },
            {"Actual": 100, "Forecasted": 80},
        )

    def test_deployments_do_not_run_workloads_or_queries(self):
        kind = "resource_group_template_deployment"
        meta = self.resources("azure-blueprints", kind)["blueprint_meta"]
        self.assertEqual(decoded(meta["template_content"])["resources"], [])
        query = self.resources("resource-graph", kind)["resource_graph_query"]
        (item,) = decoded(query["template_content"])["resources"]
        self.assertEqual(item["type"], "Microsoft.ResourceGraph/queries")
        self.assertIn(
            "virtualmachines' | project name, location, resourceGroup, tags",
            item["properties"]["query"],
        )

    def test_delegation_and_management_group_scopes(self):
        definition = self.resources("azure-lighthouse", "lighthouse_definition")["msp_access"]
        self.assertEqual(definition["scope"], "${data.azurerm_subscription.current.id}")
        self.assertEqual(
            {a["principal_id"] for a in definition["authorization"]},
            {"${var.managing_principal_id}"},
        )
        groups = self.resources("management-groups", "management_group")
        self.assertEqual(set(groups), {"platform", "workloads", "sandbox", "decommissioned"})
        export = self.docs["management-groups"]["monitoring.tf"]["resource"]
        (config,) = [b["azapi_resource"]["activity_logs"] for b in export if "azapi_resource" in b]
        self.assertEqual(
            config["body"]["properties"]["workspaceId"],
            "${azurerm_log_analytics_workspace.main[0].id}",
        )

    def test_assignment_boundaries_and_waiver(self):
        case = "azure-policy-initiatives"
        self.assertIsNone(self.default(case, "tag_inheritance"))
        policy = self.resources(case, "resource_group_policy_assignment")["tag_inheritance"]
        self.assertEqual(policy["count"], "${var.tag_inheritance == null ? 0 : 1}")
        self.assertEqual(policy["enforce"], "${local.enforce_tag_inheritance}")
        case = "azure-tags-governance"
        rule = self.resources(case, "policy_definition")["inherit_rg_tags"]
        self.assertIn("tags['Environment']", rule["policy_rule"])
        self.assertFalse(
            any(
                "policy_assignment" in k
                for d in self.docs[case].values()
                for b in d.get("resource", [])
                for k in b
            )
        )
        waiver = self.resources("policy-exemptions", "resource_group_policy_exemption")[
            "dev_exemption"
        ]
        self.assertEqual(
            waiver["policy_assignment_id"],
            "${azurerm_resource_group_policy_assignment.audit_disk_encryption.id}",
        )
        self.assertEqual(waiver["expires_on"], "${var.exemption_expiry_date}")
        self.assertEqual(
            self.default("policy-exemptions", "exemption_expiry_date"), "2026-12-31T00:00:00Z"
        )

    def test_sovereign_default_and_two_caf_controls(self):
        case = "sovereign-landing-zone"
        policy = self.resources(case, "subscription_policy_assignment")["allowed_locations"]
        self.assertEqual(self.default(case, "location"), "eastus2")
        self.assertCountEqual(
            decoded(policy["parameters"])["listOfAllowedLocations"]["value"],
            ["usgovarizona", "usgovvirginia", "usgovtexas"],
        )
        case = "policy-governance-landing-zone"
        controls = self.resources(case, "policy_set_definition")["caf_baseline"]
        self.assertEqual(
            {x["reference_id"] for x in controls["policy_definition_reference"]},
            {"require-caf-tags", "restrict-locations"},
        )
        self.assertIn("caf_baseline", self.resources(case, "resource_group_policy_assignment"))

    def test_optional_certificate_schedule_and_hsm(self):
        case = "azure-key-vault-advanced"
        self.assertIsNone(self.default(case, "certificate_lifecycle"))
        data = json.loads(
            (inventory.ROOT / self.rows[case][0]["source"]).read_text(encoding="utf-8")
        )
        (hourly,) = [r["properties"] for r in data["resources"] if r["type"].endswith("/schedules")]
        self.assertEqual(hourly["isEnabled"], "[parameters('profile').activate]")
        case = "key-vault-managed-hsm"
        hsm = self.resources(case, "key_vault_managed_hardware_security_module")["main"]
        self.assertIs(self.default(case, "deploy_managed_hsm"), False)
        self.assertEqual(
            (hsm["count"], hsm["sku_name"]), ("${var.deploy_managed_hsm ? 1 : 0}", "Standard_B1")
        )

    def test_only_one_defender_root_configures_subscription_plans(self):
        kind = "security_center_subscription_pricing"
        plans = self.resources("defender-for-cloud", kind)
        self.assertEqual(
            {p["resource_type"] for p in plans.values()},
            {"VirtualMachines", "SqlServers", "StorageAccounts", "Containers", "KeyVaults", "Arm"},
        )
        other = "microsoft-defender-for-cloud"
        self.assertFalse(self.resources(other, kind))
        workspace = self.resources(other, "security_center_workspace")["main"]
        self.assertEqual(workspace["scope"], "${data.azurerm_subscription.current.id}")

    def test_directory_federation_and_admin_membership(self):
        directory = self.resources("entra-external-id", "aadb2c_directory")["main"]
        self.assertEqual(directory["sku_name"], "PremiumP1")
        case = "managed-identity-federation"
        binding = self.resources(case, "federated_identity_credential")["aks"]
        self.assertTrue(binding["subject"].startswith("system:serviceaccount:"))
        role = self.resources(case, "role_assignment")["storage_reader"]
        self.assertEqual(role["role_definition_name"], "Storage Blob Data Reader")
        reader = self.resources("pim-conditional-access", "role_assignment")["readonly_reader"]
        self.assertEqual(reader["principal_id"], "${azuread_group.readonly_users.object_id}")
