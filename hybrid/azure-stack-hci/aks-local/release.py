"""Write a namespaced manifest for an immutable edge receipt release."""
import argparse
import json
from pathlib import Path
import re


def render(image):
    if not re.fullmatch(r"[a-z0-9][a-z0-9.:/_-]*@sha256:[0-9a-f]{64}", image):
        raise ValueError("Provide a registry image with an immutable sha256 digest")
    label = {"app": "edge-receipts"}
    port = {"name": "http", "port": 8080, "targetPort": "http"}
    service = {"apiVersion": "v1", "kind": "Service", "metadata": {"name": "edge-receipts"},
               "spec": {"clusterIP": "None", "selector": label, "ports": [port]}}
    container = {"name": "receipts", "image": image, "imagePullPolicy": "IfNotPresent",
                 "ports": [{"name": "http", "containerPort": 8080}],
                 "readinessProbe": {"httpGet": {"path": "/release", "port": "http"}, "periodSeconds": 2},
                 "resources": {"requests": {"cpu": "20m", "memory": "32Mi"}, "limits": {"cpu": "250m", "memory": "96Mi"}},
                 "securityContext": {"allowPrivilegeEscalation": False, "readOnlyRootFilesystem": True,
                                     "capabilities": {"drop": ["ALL"]}},
                 "volumeMounts": [{"name": "receipts", "mountPath": "/receipts"}]}
    pod = {"automountServiceAccountToken": False, "nodeSelector": {"kubernetes.io/os": "linux", "workload": "edge"},
           "securityContext": {"runAsNonRoot": True, "runAsUser": 65532, "runAsGroup": 65532, "fsGroup": 65532,
                               "seccompProfile": {"type": "RuntimeDefault"}}, "containers": [container]}
    claim = {"metadata": {"name": "receipts"}, "spec": {"accessModes": ["ReadWriteOnce"],
             "resources": {"requests": {"storage": "1Gi"}}}}
    workload = {"apiVersion": "apps/v1", "kind": "StatefulSet", "metadata": {"name": "edge-receipts"},
                "spec": {"serviceName": "edge-receipts", "replicas": 1, "selector": {"matchLabels": label},
                         "persistentVolumeClaimRetentionPolicy": {"whenDeleted": "Retain", "whenScaled": "Retain"},
                         "template": {"metadata": {"labels": label}, "spec": pod}, "volumeClaimTemplates": [claim]}}
    return {"apiVersion": "v1", "kind": "List", "items": [service, workload]}


def write_release(directory, image):
    resources = render(image)
    directory.mkdir(parents=True, exist_ok=True)
    (directory / "receipts.json").write_text(json.dumps(resources, indent=2) + "\n", encoding="utf-8")
    (directory / "kustomization.yaml").write_text("apiVersion: kustomize.config.k8s.io/v1beta1\nkind: Kustomization\nresources: [receipts.json]\n",
                                                  encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("directory", type=Path)
    parser.add_argument("image")
    args = parser.parse_args()
    write_release(args.directory, args.image)
