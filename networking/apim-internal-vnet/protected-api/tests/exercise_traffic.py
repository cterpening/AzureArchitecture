"""Exercise projected API paths with local TLS proxies, separate private networks and the shipped backend."""
from contextlib import ExitStack
import json
from pathlib import Path
import subprocess
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
NODE = "mirror.gcr.io/library/node@sha256:0b019592717d952c939500c73f855a8441f7b6d0b9ad4b4cdcaf086c7de477c4"
NGINX = "nginxinc/nginx-unprivileged@sha256:0c79d56aee561a1d81c63f00eee5fb5fe29279560cdc55e91425133104c7fbe6"


def exercise(work, openssl, contract, blocked, published):
    def docker(*args, check=True):
        return subprocess.run(["docker", *args], check=check, capture_output=True, text=True)

    subprocess.run([openssl, "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
                    "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost,DNS:manager,DNS:site,DNS:api.example.com",
                    "-keyout", str(work / "key.pem"), "-out", str(work / "cert.pem")], check=True, capture_output=True)
    (work / "key.pem").chmod(0o644)  # Ephemeral fixture readable by the non-root NGINX containers.
    def service(name, content):
        conf = f"""pid /tmp/nginx.pid;
events {{}}
http {{
  server {{
    listen 8443 ssl;
    ssl_certificate /lab/cert.pem;
    ssl_certificate_key /lab/key.pem;
    proxy_ssl_verify on;
    proxy_ssl_trusted_certificate /lab/cert.pem;
    proxy_ssl_server_name on;
    {content}
  }}
}}
"""
        (work / (name + ".conf")).write_text(conf, encoding="utf-8")

    service("site", "location / { proxy_pass http://origin:8080; }")
    keys = {scope: uuid.uuid4().hex for scope in contract}
    # The credential values belong only to this disposable APIM-policy fixture.
    rules = []
    for scope, (path, rewritten) in contract.items():
        rules.append(f"""location = {path} {{
          if ($request_method != GET) {{ return 405; }}
          if ($http_ocp_apim_subscription_key != {keys[scope]}) {{ return 401; }}
          proxy_set_header Ocp-Apim-Subscription-Key "";
          proxy_ssl_name site;
          proxy_pass https://site:8443{rewritten}?;
        }}""")
    service("manager", "\n".join(rules) + "\nlocation / { return 404; }")
    assert published.endswith("*")
    service("edge", f"""location = {blocked} {{ return 403; }}
      location {published[:-1]} {{ proxy_ssl_name manager; proxy_pass https://manager:8443; }}
      location / {{ return 502; }}""")
    tag = "api-test-" + uuid.uuid4().hex[:8]
    with ExitStack() as cleanup:
        nets = {}
        for name in ("front", "api", "backend", "site"):
            nets[name] = f"{tag}-{name}"
            docker("network", "create", "--internal", nets[name])
            cleanup.callback(docker, "network", "rm", nets[name])

        def start(name, network, extra, image, command):
            label = f"{tag}-{name}"
            arguments = ["run", "--detach", "--name", label, "--network", nets[network], "--network-alias", name,
                         "--cap-drop=ALL", "--mount", f"type=bind,source={work},target=/lab,readonly"]
            docker(*arguments, *extra, image, *command)
            cleanup.callback(docker, "rm", "-f", label)
            return label

        origin = start("origin", "site", ["--user", "node", "--mount", f"type=bind,source={ROOT / 'backend.cjs'},target=/srv/backend.cjs,readonly"],
                       NODE, ["node", "/srv/backend.cjs"])
        def proxy(name, net):
            return start(name, net, [], NGINX, ["nginx", "-c", f"/lab/{name}.conf", "-g", "daemon off;"])
        site = proxy("site", "site")
        docker("network", "connect", "--alias", "site", nets["backend"], site)
        manager = proxy("manager", "backend")
        docker("network", "connect", "--alias", "manager", nets["api"], manager)
        edge = start("edge", "api", [], NGINX, ["nginx", "-c", "/lab/edge.conf", "-g", "daemon off;"])
        docker("network", "connect", "--alias", "api.example.com", nets["front"], edge)
        outside = start("outside", "front", ["--user", "node", "-e", "NODE_EXTRA_CA_CERTS=/lab/cert.pem"], NODE,
                        ["node", "-e", "setInterval(() => {}, 60000)"])
        client = start("client", "api", ["--user", "node", "-e", "NODE_EXTRA_CA_CERTS=/lab/cert.pem"], NODE,
                       ["node", "-e", "setInterval(() => {}, 60000)"])
        timeout = time.monotonic() + 20
        probe = """fetch('https://manager:8443/internal/status').then(r=>console.log(r.status))"""
        while time.monotonic() < timeout and docker("exec", client, "node", "-e", probe, check=False).returncode:
            time.sleep(0.2)
        def request(path, key=None):
            get = """const [path,key]=process.argv.slice(1);
fetch('https://api.example.com:8443'+path,{headers:key?{'Ocp-Apim-Subscription-Key':key}:{}})
.then(async r => console.log(JSON.stringify([r.status,await r.text()])))"""
            return json.loads(docker("exec", outside, "node", "-e", get, path, key or "").stdout)
        status, body = request("/external/status?subscription-key=fixture-only", keys["external"])
        assert status == 200 and json.loads(body) == {"service": "protected-api", "scope": "external"}, (status, body)
        assert request("/external/status")[0] == request("/external/status", keys["internal"])[0] == 401
        assert request(blocked, keys["external"])[0] == 403
        assert request("/internal/status", keys["internal"])[0] == request("/portal", keys["external"])[0] == 502

        private = """const [key,expected]=process.argv.slice(1);
fetch('https://manager:8443/internal/status',{headers:{'Ocp-Apim-Subscription-Key':key}})
.then(async r => {if(r.status!==Number(expected) || (r.ok && (await r.json()).scope!=='internal')) process.exit(1)})"""
        docker("exec", client, "node", "-e", private, keys["internal"], "200")
        docker("exec", client, "node", "-e", private, keys["external"], "401")
        for target, network, port in ((site, "backend", 8443), (origin, "site", 8080)):
            ip = json.loads(docker("inspect", target).stdout)[0]["NetworkSettings"]["Networks"][nets[network]]["IPAddress"]
            denied = """const s=require('node:net').connect(Number(process.argv[2]),process.argv[1]);
s.setTimeout(1500,()=>s.destroy());s.once('connect',()=>process.exit(1));s.once('error',()=>s.destroy())"""
            docker("exec", client, "node", "-e", denied, ip, str(port))
        print("Real TLS fixture checks passed for public and private scopes, missing and wrong keys, WAF and sink paths, stripped keys and backend isolation.")
