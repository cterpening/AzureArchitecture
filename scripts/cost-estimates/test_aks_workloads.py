"""Keep existing-cluster requests separate from marginal VM prices."""

import io
import json
import unittest
from contextlib import redirect_stderr, redirect_stdout
from unittest.mock import patch

import aks_workloads as aks


class AKSWorkloadTests(unittest.TestCase):
    def test_full_month_templates_and_units(self):
        rows = aks.scenarios()
        self.assertEqual(
            [(r["path"], r["variant"], r["replicas"], r["vcpuHours"], r["gibHours"]) for r in rows],
            [
                (aks.AGENT, "hpa-min", 2, "365", "365"),
                (aks.AGENT, "hpa-max", 10, "1825", "1825"),
                (aks.GITOPS, "both-overlays", 2, "14.6", "22.8125"),
                (aks.TERMINAL, "terminal", 2, "146", "182.5"),
                (aks.RELEASE, "manifests", 2, "14.6", "22.8125"),
                (aks.RELEASE, "helm", 4, "29.2", "45.625"),
            ],
        )
        for row in rows:
            self.assertIsNone(row["monthlyUSD"])
            self.assertEqual(row["hours"], 730)
            if row["path"] in (aks.GITOPS, aks.RELEASE):
                self.assertEqual(row["targets"], ["staging", "production"])

    def test_release_engine_selection_and_gitops_bicep_parity(self):
        stage = aks._text(aks.RELEASE + "/deploy-stage.yml")
        self.assertIn("DEPLOYMENT_ENGINE: ${{ parameters.deploymentEngine }}", stage)
        dispatch = aks._text(aks.RELEASE + "/deploy-stage.sh")
        self.assertIn('case "${DEPLOYMENT_ENGINE:-manifests}" in', dispatch)
        self.assertIn('manifests) python3 "$root/release.py"', dispatch)
        self.assertIn('helm) python3 "$root/helm_release.py" deploy', dispatch)
        bicep = aks._text(aks.GITOPS + "/bicep/main.bicep")
        self.assertIn("var stages = ['staging', 'production']", bicep)
        self.assertIn("namespace: 'delivery-${stage}'", bicep)
        self.assertIn("path: '${configurationPath}/${stage}'", bicep)

    def test_changed_capacity_or_stages_stop_the_comparison(self):
        read = aks._text
        for path, before, after in (
            (aks.AGENT + "/workload.yaml", "250m", "500m"),
            (aks.AGENT + "/workload.yaml", "maxReplicas: 10", "maxReplicas: 12"),
            (aks.TERMINAL + "/workload.yaml", "128Mi", "128Gi"),
            (aks.GITOPS + "/config/base/deployment.yaml", "replicas: 1", "replicas: 2"),
            (aks.GITOPS + "/config/production/kustomization.yaml", "../base", "../other"),
            (
                aks.GITOPS + "/config/staging/kustomization.yaml",
                "resources:",
                "patches: []\nresources:",
            ),
            (aks.RELEASE + "/azure-pipelines.yml", "stage: Production", "stage: Staging"),
            (aks.RELEASE + "/deploy.json", '"cpu": "10m"', '"cpu": "0.1"'),
            (aks.RELEASE + "/chart/templates/app.yaml", "replicas: 2", "replicas: 3"),
            (aks.RELEASE + "/chart/templates/app.yaml", "backoffLimit: 0", "backoffLimit: 2"),
        ):
            with self.subTest(path=path, changed=after):
                original = read(path)
                self.assertIn(before, original)
                changed = original.replace(before, after, 1)
                with patch.object(aks, "_text", lambda p: changed if p == path else read(p)):
                    with self.assertRaises(ValueError):
                        aks.scenarios()

    def test_reduced_hours_selected_count_and_one_stage(self):
        with redirect_stdout(io.StringIO()) as stdout:
            aks.main(["--hours", "8", "--agent-replicas", "7", "--stage", "production"])
        result = json.loads(stdout.getvalue())
        self.assertNotIn("conditionalCompute", result)
        rows = result["scenarios"]
        self.assertEqual([row["replicas"] for row in rows], [7, 1, 2, 1, 2])
        self.assertEqual([row["vcpuHours"] for row in rows], ["14", "0.08", "1.6", "0.08", "0.16"])
        self.assertEqual([row["gibHours"] for row in rows], ["14", "0.125", "2", "0.125", "0.25"])
        self.assertEqual(rows[0]["variant"], "hpa-selected")
        self.assertEqual(rows[-1]["targets"], ["production"])
        for count in (2, 10):
            self.assertEqual(aks.scenarios(agent_replicas=count)[0]["replicas"], count)

    def test_optional_node_bills_one_vm_for_its_own_hours(self):
        quote = aks.extra_node()
        self.assertEqual(quote["meterId"], "aa182a10-b13d-41c5-8028-2cb317e7d050")
        self.assertEqual((quote["hourlyUSD"], quote["monthlyUSD"]), ("0.192", "140.16"))
        with redirect_stdout(io.StringIO()) as stdout:
            aks.main(["--hours", "24", "--extra-node-hours", "12"])
        result = json.loads(stdout.getvalue())
        self.assertEqual(result["conditionalCompute"]["monthlyUSD"], "2.304")
        self.assertEqual(result["scenarios"], aks.scenarios(hours=24))
        with patch.object(aks, "SNAPSHOT", aks.date(2017, 1, 1)), self.assertRaises(ValueError):
            aks.extra_node()

    def test_reject_invalid_overrides(self):
        for bad in (0, 731, -1, 1.5, True, "2"):
            for fn in (aks.scenarios, aks.extra_node):
                with self.subTest(value=bad, fn=fn), self.assertRaises(ValueError):
                    fn(hours=bad)
        for bad in (1, 11, 2.5, "3", True):
            with self.subTest(count=bad), self.assertRaises(ValueError):
                aks.scenarios(agent_replicas=bad)
        with self.assertRaises(ValueError):
            aks.scenarios(stage="dev")
        with redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            aks.main(["--extra-node-hours", "0"])


if __name__ == "__main__":
    unittest.main()
