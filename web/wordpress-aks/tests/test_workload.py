"""Validate the rendered native objects against the pinned Kubernetes 1.36 schemas."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

import kubernetes_validate
import yaml

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from render import render

OUTPUTS = {"mysqlHost": "mysql-wpaks.mysql.database.azure.com", "vaultName": "kv-wordpress",
           "clientId": "00000000-0000-0000-0000-000000000002", "tenantId": "00000000-0000-0000-0000-000000000003"}


class Workload(unittest.TestCase):
    def objects(self, **options):
        result = render(OUTPUTS, "trident-anf", "https://wp.example.com", **options)
        self.assertNotIn("supplied-by-renderer", json.dumps(result))
        for item in result["items"]:
            if item["kind"] != "SecretProviderClass":
                kubernetes_validate.validate(item, "1.36.0", strict=True)
        return {item["kind"]: item for item in result["items"]}

    def test_example_storage_class(self):
        storage = yaml.safe_load((ROOT / "kubernetes/anf-storageclass.example.yaml").read_text())
        kubernetes_validate.validate(storage, "1.36.0", strict=True)
        self.assertEqual(storage["provisioner"], "csi.trident.netapp.io")
        self.assertEqual(storage["parameters"]["backendType"], "azure-netapp-files")
        self.assertEqual(storage["reclaimPolicy"], "Retain")

    def test_private_first_install(self):
        objects = self.objects()
        self.assertNotIn("Ingress", objects)
        self.assertNotIn("HorizontalPodAutoscaler", objects)
        self.assertEqual(objects["NetworkPolicy"]["spec"]["ingress"], [])
        self.assertEqual(objects["Service"]["spec"]["type"], "ClusterIP")
        claim = objects["PersistentVolumeClaim"]
        self.assertEqual(claim["spec"]["accessModes"], ["ReadWriteMany"])
        self.assertEqual(claim["spec"]["storageClassName"], "trident-anf")
        service = objects["ServiceAccount"]
        pod = objects["Deployment"]["spec"]["template"]
        self.assertEqual(pod["spec"]["serviceAccountName"], service["metadata"]["name"])
        self.assertEqual(pod["metadata"]["labels"]["azure.workload.identity/use"], "true")
        app = pod["spec"]["containers"][0]
        self.assertIn("@sha256:", app["image"])
        self.assertEqual(dict((v["name"], v["value"]) for v in app["env"])["WORDPRESS_DB_HOST"], OUTPUTS["mysqlHost"])
        volumes = {v["name"]: v for v in pod["spec"]["volumes"]}
        self.assertEqual(volumes["uploads"]["persistentVolumeClaim"]["claimName"], claim["metadata"]["name"])
        self.assertEqual(volumes["secrets"]["csi"]["driver"], "secrets-store.csi.k8s.io")
        csi = objects["SecretProviderClass"]
        self.assertEqual(csi["metadata"]["name"], volumes["secrets"]["csi"]["volumeAttributes"]["secretProviderClass"])
        self.assertEqual(csi["spec"]["provider"], "azure")
        params = csi["spec"]["parameters"]
        self.assertEqual(params["clientID"], service["metadata"]["annotations"]["azure.workload.identity/client-id"])
        self.assertEqual(params["tenantId"], OUTPUTS["tenantId"])
        mounted = [yaml.safe_load(v) for v in yaml.safe_load(params["objects"])["array"]]
        self.assertEqual({v["objectName"] for v in mounted}, {"wordpress-db-password", "wordpress-signing-secret"})
        config = objects["ConfigMap"]["data"]["wp-config.php"]
        self.assertIn("MYSQLI_CLIENT_SSL", config)
        self.assertIn("hash_hmac('sha512'", config)

    def test_private_ingress_and_autoscale(self):
        objects = self.objects(ingress_class="trusted-private", ingress_namespace="ingress-internal",
                               tls_secret="site-certificate", max_replicas=4,
                               image="example.azurecr.io/wordpress@sha256:" + "a" * 64)
        app = objects["Deployment"]["spec"]["template"]["spec"]["containers"][0]
        self.assertTrue(app["image"].startswith("example.azurecr.io/wordpress@sha256:"))
        ingress = objects["Ingress"]["spec"]
        self.assertEqual(ingress["ingressClassName"], "trusted-private")
        self.assertEqual(ingress["tls"], [{"hosts": ["wp.example.com"], "secretName": "site-certificate"}])
        backend = ingress["rules"][0]["http"]["paths"][0]["backend"]["service"]
        self.assertEqual(backend["name"], objects["Service"]["metadata"]["name"])
        policy = objects["NetworkPolicy"]["spec"]["ingress"][0]
        self.assertEqual(policy["from"][0]["namespaceSelector"]["matchLabels"]["kubernetes.io/metadata.name"], "ingress-internal")
        scale = objects["HorizontalPodAutoscaler"]["spec"]
        self.assertEqual(scale["maxReplicas"], 4)
        self.assertEqual(scale["scaleTargetRef"]["name"], objects["Deployment"]["metadata"]["name"])
        self.assertNotIn("replicas", objects["Deployment"]["spec"])

    def test_invalid_inputs(self):
        with self.assertRaises(ValueError):
            render(OUTPUTS, "trident-anf", "http://wp.example.com")
        with self.assertRaises(ValueError):
            self.objects(ingress_class="missing-certificate")
        with self.assertRaises(ValueError):
            self.objects(max_replicas=0)
        with self.assertRaises(ValueError):
            self.objects(image="example.azurecr.io/wordpress:latest")

    def test_command_output_is_repeatable(self):
        with tempfile.TemporaryDirectory() as temp:
            fixture = Path(temp) / "outputs.json"
            fixture.write_text(json.dumps(OUTPUTS), encoding="utf-8")
            cmd = [sys.executable, str(ROOT / "render.py"), "--outputs", str(fixture), "--storage-class",
                   "trident-anf", "--site-url", "https://wp.example.com"]
            first = subprocess.check_output(cmd)
            self.assertEqual(subprocess.check_output(cmd), first)
            self.assertEqual(json.loads(first)["kind"], "List")


if __name__ == "__main__":
    unittest.main()
