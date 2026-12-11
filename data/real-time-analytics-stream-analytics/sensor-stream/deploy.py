"""Render the Kubernetes ingest, Kafka relay, processor, schema Job and internal HTTP Service."""
import argparse
import json
import re


def objects(image, namespace, cosmos_url, client_id=None, gateway=None, local=False):
    if not local and not re.fullmatch(r".+@sha256:[0-9a-f]{64}", image):
        raise ValueError("Pin the published application image by digest")
    if not local and not cosmos_url.startswith("https://"):
        raise ValueError("Use an HTTPS Cosmos endpoint")
    if not local and not client_id:
        raise ValueError("Set the client ID for the Cosmos workload identity")

    def meta(name):
        return {"name": name, "namespace": namespace}

    def secret(key, secret_name, item):
        return {"name": key, "valueFrom": {"secretKeyRef": {"name": secret_name, "key": item}}}

    account = meta("sensor-source")
    if client_id:
        account["annotations"] = {"azure.workload.identity/client-id": client_id}
    result = [{"apiVersion": "v1", "kind": "ServiceAccount", "metadata": account},
              {"apiVersion": "v1", "kind": "ServiceAccount", "metadata": meta("sensor-worker")}]
    for role in ["ingest", "relay", "process", "schema"]:
        name = "sensor-" + role
        labels = {"app": name}
        env = []
        if role in {"ingest", "relay"}:
            if not local:
                labels["azure.workload.identity/use"] = "true"
            env.append({"name": "COSMOS_ENDPOINT", "value": cosmos_url})
            if local:
                env += [{"name": "LOCAL_TEST", "value": "1"}, secret("COSMOS_TEST_KEY", "sensor-fixture", "key")]
        if role == "ingest":
            env.append(secret("INGEST_TOKEN", "sensor-ingress", "token"))
        if role in {"relay", "process"}:
            env += [secret("KAFKA_CONFIG", name, "kafka"), {"name": "KAFKA_TOPIC", "value": "sensor-readings"}]
        if role in {"schema", "process"}:
            env.append(secret("PG_DSN", name, "postgres"))
        if role == "process":
            env.append({"name": "KAFKA_GROUP", "value": "sensor-projection"})
        container = {"name": role, "image": image, "args": [role], "env": env,
                     "resources": {"requests": {"cpu": "50m", "memory": "96Mi"}, "limits": {"memory": "384Mi"}},
                     "securityContext": {"allowPrivilegeEscalation": False, "readOnlyRootFilesystem": True,
                                         "capabilities": {"drop": ["ALL"]}}}
        if role == "ingest":
            container["ports"] = [{"containerPort": 8080}]
            container["readinessProbe"] = {"httpGet": {"path": "/health", "port": 8080}, "periodSeconds": 3}
        spec = {"serviceAccountName": "sensor-source" if role in {"ingest", "relay"} else "sensor-worker",
                "automountServiceAccountToken": False, "containers": [container],
                "securityContext": {"runAsNonRoot": True, "runAsUser": 10001, "seccompProfile": {"type": "RuntimeDefault"}}}
        template = {"metadata": {"labels": labels}, "spec": spec}
        if role == "schema":
            spec["restartPolicy"] = "OnFailure"
            result.append({"apiVersion": "batch/v1", "kind": "Job", "metadata": meta(name),
                           "spec": {"backoffLimit": 6, "template": template}})
        else:
            result.append({"apiVersion": "apps/v1", "kind": "Deployment", "metadata": meta(name), "spec": {
                "replicas": 1, "selector": {"matchLabels": {"app": name}}, "template": template}})
    result.append({"apiVersion": "v1", "kind": "Service", "metadata": meta("sensor-ingest"), "spec": {
        "type": "ClusterIP", "selector": {"app": "sensor-ingest"}, "ports": [{"port": 80, "targetPort": 8080}]}})
    if gateway:
        result.append({"apiVersion": "gateway.networking.k8s.io/v1", "kind": "HTTPRoute", "metadata": meta("sensor-ingest"),
            "spec": {"parentRefs": [{"name": gateway}], "rules": [{"matches": [{"path": {"type": "Exact", "value": "/readings"}}],
                "backendRefs": [{"name": "sensor-ingest", "port": 80}]}]}})
    return {"apiVersion": "v1", "kind": "List", "items": result}


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--image", required=True)
    cli.add_argument("--namespace", required=True)
    cli.add_argument("--cosmos-url", required=True)
    cli.add_argument("--client-id", required=True)
    cli.add_argument("--gateway")
    args = cli.parse_args()
    print(json.dumps(objects(args.image, args.namespace, args.cosmos_url, args.client_id, args.gateway), indent=2))


if __name__ == "__main__":
    main()
