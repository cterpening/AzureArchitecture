"""Local contracts for the Azure DevOps CI and deployment examples."""
from pathlib import Path
import unittest

import yaml


EXAMPLES = Path(__file__).resolve().parents[2] / "devops/cicd-pipeline-azure-devops/examples"


class PipelineExamples(unittest.TestCase):
    def test_stages_follow_ci_branch_and_reference_real_templates(self):
        pipeline = yaml.safe_load((EXAMPLES / "azure-pipelines-cd.yml").read_text())
        branches = pipeline["resources"]["pipelines"][0]["trigger"]["branches"]["include"]
        stages = {stage["stage"]: stage for stage in pipeline["stages"]}
        self.assertEqual(set(branches), {"main", "develop"})
        self.assertEqual(stages["DeployStaging"]["dependsOn"], [])
        self.assertEqual(stages["DeployProduction"]["dependsOn"], "DeployStaging")
        for stage in stages.values():
            branch = "develop" if stage["stage"] == "DeployDev" else "main"
            self.assertIn("resources.pipeline.buildPipeline.sourceBranch", stage["condition"])
            self.assertIn(f"refs/heads/{branch}", stage["condition"])
            steps = stage["jobs"][0]["strategy"]["runOnce"]["deploy"]["steps"]
            for step in steps:
                if "template" not in step:
                    continue
                template = yaml.safe_load((EXAMPLES / step["template"]).read_text())
                parameters = template["parameters"]
                required = {p["name"] for p in parameters if "default" not in p}
                supplied = set(step["parameters"])
                self.assertTrue(required <= supplied <= {p["name"] for p in parameters})
