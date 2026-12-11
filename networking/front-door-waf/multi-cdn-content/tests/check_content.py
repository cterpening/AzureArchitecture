"""Evaluate both CDN configurations and exercise two independent HTTP caches with the deployed asset code."""
import argparse
import base64
from contextlib import ExitStack
import hashlib
import http.client
import json
from pathlib import Path
import re
import subprocess
import tempfile
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
SUB = "00000000-0000-0000-0000-000000000001"
NODE = "mirror.gcr.io/library/node@sha256:0b019592717d952c939500c73f855a8441f7b6d0b9ad4b4cdcaf086c7de477c4"
NGINX = "nginxinc/nginx-unprivileged@sha256:0c79d56aee561a1d81c63f00eee5fb5fe29279560cdc55e91425133104c7fbe6"


def verify_cloudfront():
    spec = json.loads((ROOT / "cloudfront/stack.json").read_text(encoding="utf-8"))
    resources = spec["Resources"]
    config = resources["Distribution"]["Properties"]["DistributionConfig"]
    assert config["Aliases"] == [{"Ref": "AssetHostname"}] and config["ViewerCertificate"]["AcmCertificateArn"] == {"Ref": "CertificateArn"}
    assert config["WebACLId"] == {"Fn::GetAtt": ["EdgeWaf", "Arn"]}
    waf = resources["EdgeWaf"]["Properties"]
    assert waf["Scope"] == "CLOUDFRONT" and waf["Rules"][0]["Action"] == {"Block": {}}
    assert waf["Rules"][0]["Statement"]["ByteMatchStatement"]["SearchString"] == "/waf-check"
    group, = config["OriginGroups"]["Items"]
    members = [m["OriginId"] for m in group["Members"]["Items"]]
    assert members == ["primary", "secondary"]
    assert group["FailoverCriteria"]["StatusCodes"]["Items"] == [500, 502, 503, 504]
    for origin, parameter in zip(config["Origins"], ["PrimaryOrigin", "SecondaryOrigin"], strict=True):
        assert origin["DomainName"] == {"Ref": parameter} and origin["CustomOriginConfig"]["OriginProtocolPolicy"] == "https-only"
    default = config["DefaultCacheBehavior"]
    assets, = config["CacheBehaviors"]
    assert default["TargetOriginId"] == assets["TargetOriginId"] == group["Id"]
    assert assets["PathPattern"] == "/assets/*" and assets["ViewerProtocolPolicy"] == default["ViewerProtocolPolicy"] == "redirect-to-https"
    policies = [resources[b["CachePolicyId"]["Ref"]]["Properties"]["CachePolicyConfig"] for b in (default, assets)]
    assert [(p["MinTTL"], p["DefaultTTL"], p["MaxTTL"]) for p in policies] == [(0, 0, 0), (0, 0, 86400)]
    assert all(p["ParametersInCacheKeyAndForwardedToOrigin"]["QueryStringsConfig"]["QueryStringBehavior"] == "none" for p in policies)
    assert all(e["ErrorCachingMinTTL"] == 0 for e in config["CustomErrorResponses"])
    return members


def snapshots(cli, temp):
    template = temp / "azure.json"
    subprocess.run([cli, "build", str(ROOT / "bicep/main.bicep"), "--outfile", str(template)], check=True)
    inputs = dict(nameSuffix="test0123", listenerHost="assets.example.com",
                  certificateIdentityId=f"/subscriptions/{SUB}/resourceGroups/keys/providers/Microsoft.ManagedIdentity/userAssignedIdentities/reader",
                  certificateResourceId=f"/subscriptions/{SUB}/resourceGroups/keys/providers/Microsoft.KeyVault/vaults/certs/secrets/assets")
    params = temp / "case.bicepparam"
    cmd = [cli, "snapshot", str(params), "--mode", "overwrite", "--resource-group", "assets", "--location", "eastus2", "--subscription-id", SUB]
    settings = {}
    for mode, alternate, version, invalid in [
        ("edge", "", "v1", False), ("canary", "dabcd123.cloudfront.net", "v1", False),
        ("cloudfront", "dabcd123.cloudfront.net", "v2", False), ("cloudfront", "", "v1", True),
    ]:
        values = {**inputs, "trafficMode": mode, "alternativeHost": alternate, "release": version}
        params.write_text("using './azure.json'\n" + "".join(
            f"param {key} = json('{json.dumps(value)}')\n" for key, value in values.items()), encoding="utf-8")
        run = subprocess.run(cmd, capture_output=True, text=True)
        if invalid:
            assert run.returncode and "Supply the CloudFront" in run.stderr + run.stdout
            continue
        assert run.returncode == 0, run.stderr + run.stdout
        graph = json.loads((temp / "case.snapshot.json").read_text(encoding="utf-8-sig"))["predictedResources"]
        def kind(k):
            return [r for r in graph if r["type"].split("/")[-1].lower() == k.lower()]
        endpoints = kind("trafficManagerProfiles")[0]["properties"]["endpoints"]
        assert [e["properties"]["endpointStatus"] for e in endpoints] == {
            "edge": ["Enabled"], "canary": ["Enabled", "Enabled"], "cloudfront": ["Disabled", "Enabled"]}[mode]
        assert all(e["properties"]["alwaysServe"] == "Enabled" for e in endpoints)
        assert not alternate or endpoints[1]["properties"]["target"] == alternate
        routes = {tuple(r["properties"]["patternsToMatch"]): r["properties"] for r in kind("routes")}
        assert routes[("/assets/*",)]["cacheConfiguration"]["queryStringCachingBehavior"] == "IgnoreQueryString"
        assert "cacheConfiguration" not in routes[("/*",)]
        group, = kind("originGroups")
        domain, = kind("customDomains")
        assert all(r["forwardingProtocol"] == "HttpsOnly" and r["originGroup"]["id"] == group["id"] and r["customDomains"] == [{"id": domain["id"]}] for r in routes.values())
        assert domain["properties"]["hostName"] == inputs["listenerHost"]
        apps = {s["id"]: s for s in kind("sites")}
        assert len(apps) == len(kind("origins")) == 2
        for origin in kind("origins"):
            role = origin["name"].split("/")[-1]
            p = origin["properties"]
            site = apps[p["sharedPrivateLinkResource"]["privateLink"]["id"]]
            assert p["enforceCertificateNameCheck"] and p["hostName"] == p["originHostHeader"]
            assert site["properties"]["httpsOnly"] and site["properties"]["publicNetworkAccess"] == "Enabled"
            cfg = site["properties"]["siteConfig"]
            payload = re.search(r"'([A-Za-z0-9+/=]{100,})'", cfg["appCommandLine"])
            assert payload and base64.b64decode(payload.group(1)).decode().splitlines() == (ROOT / "origin.cjs").read_text().splitlines()
            env = {item["name"]: item["value"] for item in cfg["appSettings"]}
            assert env["RELEASE"] == version and env["DEPLOYMENT_REGION"] == site["location"]
            settings[role] = env["DEPLOYMENT_REGION"]
        assert settings["primary"] != settings["secondary"]
    return settings


def exercise(docker, node, nginx, temp, roles, regions):
    def run(*args):
        return subprocess.check_output([docker, *args], text=True).strip()

    def request(port, path, method="GET"):
        conn = http.client.HTTPConnection("127.0.0.1", port, timeout=3)
        try:
            conn.request(method, path)
            r = conn.getresponse()
            return r.status, {k.lower(): v for k, v in r.getheaders()}, r.read()
        finally:
            conn.close()

    def wait_for(predicate):
        deadline = time.monotonic() + 25
        while time.monotonic() < deadline:
            try:
                if predicate():
                    return
            except OSError:
                pass
            time.sleep(0.25)
        raise AssertionError("Timed out waiting for the configured origin response")

    with ExitStack() as cleanup:
        network = "cdn-test-" + uuid.uuid4().hex[:10]
        run("network", "create", network)
        cleanup.callback(run, "network", "rm", network)
        def container(name, *args):
            run("run", "-d", "--name", name, "--network", network, *args)
            cleanup.callback(run, "rm", "-f", name)

        script = """echo v1 >/tmp/release
echo true >/tmp/ready
while true; do
  RELEASE="$(cat /tmp/release)" ORIGIN_READY="$(cat /tmp/ready)" node /srv/origin.cjs &
  echo "$!" >/tmp/app-pid
  wait "$!"
done"""
        for role in roles:
            container(network + "-" + role, "--network-alias", role, "--user", "node", "--cap-drop=ALL", "-e",
                      f"DEPLOYMENT_REGION={regions[role]}", "--mount", f"type=bind,source={ROOT / 'origin.cjs'},target=/srv/origin.cjs,readonly",
                      "--entrypoint", "sh", node, "-c", script)

        conf = temp / "nginx.conf"
        conf.write_text("""pid /tmp/nginx.pid;
events {}
http {
  proxy_cache_path /tmp/edge-cache levels=1:2 keys_zone=assets:1m;
  upstream origins { server primary:8080 max_fails=1 fail_timeout=1s; server secondary:8080 backup; }
  server {
    listen 8080;
    proxy_next_upstream error timeout http_500 http_502 http_503 http_504;
    proxy_next_upstream_tries 2;
    location /assets/ {
      proxy_cache assets;
      proxy_cache_key $uri;
      add_header X-Test-Cache $upstream_cache_status always;
      proxy_pass http://origins;
    }
    location / {
      add_header X-Test-Cache BYPASS always;
      proxy_pass http://origins;
    }
  }
}
""", encoding="utf-8")
        ports = []
        for name in ("front-door", "cloudfront"):
            label = network + "-" + name
            container(label, "-p", "127.0.0.1::8080", "--cap-drop=ALL", "--mount",
                      f"type=bind,source={conf},target=/tmp/test.conf,readonly", nginx, "nginx", "-c", "/tmp/test.conf", "-g", "daemon off;")
            port = int(run("port", label, "8080/tcp").split(":")[-1])
            wait_for(lambda: request(port, "/health")[0] == 200)
            ports.append(port)

        def change(role, version, ready):
            # Restart only this test-owned child. The container and its upstream IP stay stable.
            run("exec", network + "-" + role, "sh", "-c",
                'echo "$1" >/tmp/release && echo "$2" >/tmp/ready && kill -TERM "$(cat /tmp/app-pid)"', "change", version, ready)

        def manifest(port, version, region):
            status, headers, body = request(port, "/manifest.json")
            assert status == 200 and headers["cache-control"] == "no-store" and headers["x-test-cache"] == "BYPASS"
            assert headers["x-origin-region"] == region
            result = json.loads(body)
            assert result["release"] == version
            return result

        def asset(port, doc, cache, query=""):
            status, headers, data = request(port, doc["asset"] + query)
            assert status == 200 and headers["x-test-cache"] == cache and "s-maxage=86400" in headers["cache-control"]
            assert hashlib.sha256(data).hexdigest() == doc["sha256"]
            return data

        primary, secondary = regions["primary"], regions["secondary"]
        edge, alternate = ports
        old = manifest(edge, "v1", primary)
        body = asset(edge, old, "MISS")
        assert asset(edge, old, "HIT", "?campaign=one") == body
        change("primary", "v1", "false")
        wait_for(lambda: request(alternate, "/manifest.json")[1].get("x-origin-region") == secondary)
        assert manifest(alternate, "v1", secondary) == old
        assert asset(alternate, old, "MISS") == body and asset(alternate, old, "HIT") == body
        assert asset(edge, old, "HIT") == body
        change("secondary", "v2", "true")
        wait_for(lambda: b'"release":"v2"' in request(alternate, "/manifest.json")[2])
        new = manifest(alternate, "v2", secondary)
        assert new["asset"] != old["asset"]
        for port in ports:
            assert asset(port, new, "MISS") != body
            asset(port, new, "HIT")
            assert asset(port, old, "HIT") == body
            assert request(port, "/not-an-asset")[0] == 404
        change("primary", "v2", "true")
        wait_for(lambda: request(edge, "/manifest.json")[1].get("x-origin-region") == primary)
        assert manifest(edge, "v2", primary) == new
        print("Verified two independent caches, cold fill after loss, immutable hits, uncached releases, two coexisting asset versions and recovery.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep", default="bicep")
    parser.add_argument("--docker", default="docker")
    parser.add_argument("--node-image", default=NODE)
    parser.add_argument("--nginx-image", default=NGINX)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as scratch:
        temp = Path(scratch)
        roles = verify_cloudfront()
        regions = snapshots(args.bicep, temp)
        exercise(args.docker, args.node_image, args.nginx_image, temp, roles, regions)


if __name__ == "__main__":
    main()
