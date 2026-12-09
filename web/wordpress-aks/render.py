"""Render the WordPress objects from the public outputs of either IaC entry point."""
import argparse
import json
from pathlib import Path
import re
from urllib.parse import urlparse
from uuid import UUID

import yaml

ROOT = Path(__file__).resolve().parent
NAMESPACE = "wordpress"
LABEL = {"app": "wordpress"}
DNS_LABEL = re.compile(r"[a-z0-9](?:[-a-z0-9]*[a-z0-9])?")


def label(value):
    if not (len(value) <= 63 and DNS_LABEL.fullmatch(value)):
        raise ValueError(f"Invalid Kubernetes name: {value}")
    return value


def render(outputs, storage_class, site_url, ingress_class=None, ingress_namespace=None,
           tls_secret=None, max_replicas=1, image=None):
    url = urlparse(site_url)
    if (url.scheme != "https" or not url.hostname or url.netloc != url.hostname
            or url.path not in ("", "/") or url.params or url.query or url.fragment):
        raise ValueError("Supply a single HTTPS site hostname without credentials, ports or a path.")
    for part in url.hostname.split("."):
        label(part)
    if not 1 <= max_replicas <= 30:
        raise ValueError("Choose a maximum between 1 and 30 replicas.")
    if any((ingress_class, ingress_namespace, tls_secret)) and not all((ingress_class, ingress_namespace, tls_secret)):
        raise ValueError("Set ingress class, ingress controller namespace and TLS secret together.")
    for part in storage_class.split("."):
        label(part)
    client_id = str(UUID(outputs["clientId"]))
    tenant_id = str(UUID(outputs["tenantId"]))
    mysql_host = outputs["mysqlHost"]
    if not re.fullmatch(r"[a-z0-9-]+\.mysql\.database\.azure\.com", mysql_host):
        raise ValueError("Expected an Azure public cloud MySQL Flexible Server hostname.")
    if not re.fullmatch(r"[a-zA-Z][a-zA-Z0-9-]{1,22}[a-zA-Z0-9]", outputs["vaultName"]):
        raise ValueError("Expected an Azure Key Vault name.")

    objects = list(yaml.safe_load_all((ROOT / "kubernetes/workload.yaml").read_text(encoding="utf-8")))
    by_kind = {item["kind"]: item for item in objects}
    by_kind["ServiceAccount"]["metadata"]["annotations"]["azure.workload.identity/client-id"] = client_id
    by_kind["SecretProviderClass"]["spec"]["parameters"].update(
        clientID=client_id, tenantId=tenant_id, keyvaultName=outputs["vaultName"])
    by_kind["PersistentVolumeClaim"]["spec"]["storageClassName"] = storage_class
    container = by_kind["Deployment"]["spec"]["template"]["spec"]["containers"][0]
    if image:
        if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9./_:-]*@sha256:[a-f0-9]{64}", image):
            raise ValueError("Specify a fully qualified image pinned to its SHA-256 digest.")
        container["image"] = image
    for entry in container["env"]:
        entry["value"] = {"WORDPRESS_DB_HOST": mysql_host, "WORDPRESS_SITE_URL": site_url.rstrip("/")}[entry["name"]]
    objects.append({"apiVersion": "v1", "kind": "ConfigMap",
                    "metadata": {"name": "wordpress-config", "namespace": NAMESPACE},
                    "data": {"wp-config.php": (ROOT / "kubernetes/wp-config.php").read_text(encoding="utf-8")}})
    # A first install can be claimed through kubectl exec before opening ingress.
    ingress_rules = []
    if ingress_class:
        ingress_rules.append({"from": [{"namespaceSelector": {"matchLabels": {
            "kubernetes.io/metadata.name": label(ingress_namespace)}}}], "ports": [{"protocol": "TCP", "port": 80}]})
        objects.append({"apiVersion": "networking.k8s.io/v1", "kind": "Ingress",
                        "metadata": {"name": "wordpress", "namespace": NAMESPACE},
                        "spec": {"ingressClassName": label(ingress_class),
                                 "tls": [{"hosts": [url.hostname], "secretName": label(tls_secret)}],
                                 "rules": [{"host": url.hostname, "http": {"paths": [{
                                     "path": "/", "pathType": "Prefix", "backend": {
                                         "service": {"name": "wordpress", "port": {"name": "http"}}}}]}}]}})
    objects.append({"apiVersion": "networking.k8s.io/v1", "kind": "NetworkPolicy",
                    "metadata": {"name": "wordpress", "namespace": NAMESPACE},
                    "spec": {"podSelector": {"matchLabels": LABEL}, "policyTypes": ["Ingress"],
                             "ingress": ingress_rules}})
    if max_replicas > 1:
        objects.append({"apiVersion": "autoscaling/v2", "kind": "HorizontalPodAutoscaler",
                        "metadata": {"name": "wordpress", "namespace": NAMESPACE}, "spec": {
                            "scaleTargetRef": {"apiVersion": "apps/v1", "kind": "Deployment", "name": "wordpress"},
                            "minReplicas": 1, "maxReplicas": max_replicas, "metrics": [{
                                "type": "Resource", "resource": {"name": "cpu", "target": {
                                    "type": "Utilization", "averageUtilization": 70}}}]}})
        # The autoscaler owns the desired replica count after bootstrap.
        del by_kind["Deployment"]["spec"]["replicas"]
    return {"apiVersion": "v1", "kind": "List", "items": objects}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--outputs", required=True, type=Path)
    parser.add_argument("--storage-class", required=True)
    parser.add_argument("--site-url", required=True)
    parser.add_argument("--ingress-class")
    parser.add_argument("--ingress-namespace")
    parser.add_argument("--tls-secret")
    parser.add_argument("--max-replicas", type=int, default=1)
    parser.add_argument("--image", help="Digest-pinned image in a reachable registry")
    args = parser.parse_args()
    result = render(json.loads(args.outputs.read_text(encoding="utf-8-sig")), args.storage_class,
                    args.site_url, args.ingress_class, args.ingress_namespace, args.tls_secret, args.max_replicas, args.image)
    print(json.dumps(result, indent=2))
