"""Render the project, policies, restricted pod and group bindings for a synthetic clearing workload."""
import argparse
import json
from pathlib import Path
import re
from uuid import UUID


def render(image, reader_group, release_group):
    if not re.fullmatch(r"[^@\s]+@sha256:[0-9a-f]{64}", image):
        raise ValueError("Pin the approved Python 3 runtime to its OCI digest.")
    if UUID(reader_group) == UUID(release_group):
        raise ValueError("Separate the audit reader and release groups.")
    ns, gateway = "fsi-clearing", "fsi-gateway"
    resources = []

    def add(kind, name, *, api="v1", namespace=None, labels=None, **body):
        meta = {"name": name}
        if namespace:
            meta["namespace"] = namespace
        if labels:
            meta["labels"] = labels
        resources.append({"apiVersion": api, "kind": kind, "metadata": meta, **body})
    for name in [ns, gateway]:
        add("Namespace", name, labels={"pod-security.kubernetes.io/enforce": "restricted", "pod-security.kubernetes.io/audit": "restricted"})
    add("ServiceAccount", "reconciler", namespace=ns, automountServiceAccountToken=False)
    add("ConfigMap", "clearing-release", namespace=ns, data={"application": "reconciliation", "units": "minor"})
    add("ConfigMap", "clearing-code", namespace=ns, data={"reconcile.py": Path(__file__).with_name("reconcile.py").read_text(encoding="utf-8")})
    kubernetes_rbac = "rbac.authorization.k8s.io"
    bindings = [
        ("clearing-reader", reader_group, ["get"], [""], ["configmaps"], ["clearing-release"]),
        ("clearing-release", release_group, ["get", "patch"], ["apps"], ["deployments"], ["reconciler"])]
    for name, group, verbs, groups, kinds, names in bindings:
        add("Role", name, api=kubernetes_rbac + "/v1", namespace=ns,
            rules=[{"apiGroups": groups, "resources": kinds, "verbs": verbs, "resourceNames": names}])
        add("RoleBinding", name, api=kubernetes_rbac + "/v1", namespace=ns,
            roleRef={"apiGroup": kubernetes_rbac, "kind": "Role", "name": name},
            subjects=[{"apiGroup": kubernetes_rbac, "kind": "Group", "name": group}])
    policy = "networking.k8s.io/v1"
    add("NetworkPolicy", "default-deny", api=policy, namespace=ns, spec={"podSelector": {}, "policyTypes": ["Ingress", "Egress"]})
    add("NetworkPolicy", "approved-gateway", api=policy, namespace=ns, spec={
        "podSelector": {"matchLabels": {"app": "reconciler"}}, "policyTypes": ["Ingress"],
        "ingress": [{"from": [{"namespaceSelector": {"matchLabels": {"kubernetes.io/metadata.name": gateway}},
                                "podSelector": {"matchLabels": {"app": "settlement-gateway"}}}],
                     "ports": [{"port": 8080, "protocol": "TCP"}]}]})
    labels = {"app": "reconciler"}
    container = {"name": "reconciler", "image": image, "command": ["python", "-B", "/workload/reconcile.py"],
                 "ports": [{"name": "service", "containerPort": 8080}],
                 "securityContext": {"allowPrivilegeEscalation": False, "readOnlyRootFilesystem": True, "capabilities": {"drop": ["ALL"]}},
                 "resources": {"requests": {"cpu": "25m", "memory": "24Mi"}, "limits": {"cpu": "250m", "memory": "64Mi"}},
                 "readinessProbe": {"tcpSocket": {"port": "service"}, "periodSeconds": 2},
                 "volumeMounts": [{"name": "code", "mountPath": "/workload", "readOnly": True}]}
    pod = {"serviceAccountName": "reconciler", "automountServiceAccountToken": False,
           "securityContext": {"runAsNonRoot": True, "seccompProfile": {"type": "RuntimeDefault"}},
           "containers": [container], "volumes": [{"name": "code", "configMap": {"name": "clearing-code"}}]}
    add("Deployment", "reconciler", api="apps/v1", namespace=ns, spec={"replicas": 2, "selector": {"matchLabels": labels},
        "template": {"metadata": {"labels": labels}, "spec": pod}})
    add("Service", "reconciler", namespace=ns, spec={"type": "ClusterIP", "selector": labels,
        "ports": [{"port": 8080, "targetPort": "service"}]})
    return {"apiVersion": "v1", "kind": "List", "items": resources}


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--image", required=True)
    p.add_argument("--reader-group", required=True)
    p.add_argument("--release-group", required=True)
    args = p.parse_args()
    print(json.dumps(render(args.image, args.reader_group, args.release_group), indent=2))
