"""Exercise zonal worker loss, cache promotion and origin fallback with Redis, Sentinel and Cosmos."""
import argparse
import json
from pathlib import Path
import secrets
import tempfile

from exercise import Stack, TESTS, until


def exercise(work, openssl):
    stack = Stack(work, openssl, overlays=[TESTS / "zonal.compose.yaml"])
    admin = secrets.token_hex(24)
    token = secrets.token_hex(24)
    stack.env.update(ASE_REDIS_ADMIN=admin, ASE_REDIS_TOKEN=token)
    (work / "users.acl").write_text(f"user default on >{admin} ~* &* +@all\nuser web-object-id on >{token} ~enterprise-catalog:* +get +setex\n")
    (work / "redis-server.pem").write_bytes((work / "tls.crt").read_bytes() + (work / "tls.key").read_bytes())
    (work / "sentinel.conf").write_text(f"""port 26379
protected-mode no
sentinel resolve-hostnames yes
sentinel announce-hostnames yes
sentinel monitor catalog cache-primary 6379 2
sentinel auth-pass catalog {admin}
sentinel down-after-milliseconds catalog 1500
sentinel failover-timeout catalog 12000
sentinel parallel-syncs catalog 1
""")
    (work / "haproxy.cfg").write_text(f"""defaults
  mode tcp
  timeout connect 1s
  timeout client 10s
  timeout server 10s
frontend cache
  bind :10000 ssl crt /fixture/server.pem
  default_backend nodes
backend nodes
  option tcp-check
  tcp-check send AUTH\\ {admin}\\r\\n
  tcp-check expect string +OK
  tcp-check send INFO\\ replication\\r\\n
  tcp-check expect string role:master
  server primary cache-primary:6379 check inter 300ms fall 1 rise 1
  server replica cache-replica:6379 check inter 300ms fall 1 rise 1
""")

    def redis(node, *args):
        return stack.compose("exec", "-T", "-e", "REDISCLI_AUTH=" + admin, node, "redis-cli", "--raw", *args)

    def feature(worker, auth):
        return stack.request(worker, "https://catalog.example.test:8443/catalog", auth)

    key = "enterprise-catalog:featured"
    expected = {"featured": {"id": "featured", "title": "Private Cosmos fixture"}}
    try:
        stack.start()
        member = "Bearer " + stack.token("member", "api://web-registration")
        until(lambda: "master_link_status:up" in redis("cache-replica", "INFO", "replication"), "Redis replication")
        until(lambda: feature("client", member) == [200, expected], "initial catalog response")
        until(lambda: redis("cache-replica", "GET", key) and json.loads(redis("cache-replica", "GET", key)) == expected, "replicated cache data")
        assert 0 < int(redis("cache-primary", "TTL", key)) <= 30
        logs = stack.compose("logs", "--no-color", "web-gate")
        assert "Served by web2" in logs and "Served by web\n" in logs + "\n"
        stack.compose("stop", "-t", "1", "web")
        # Keep the primary's address registered while its process no longer services connections.
        stack.compose("pause", "cache-primary")
        until(lambda: "role:master" in redis("cache-replica", "INFO", "replication"), "Sentinel promotion", timeout=60)
        stack.compose("stop", "-t", "1", "api-gate")
        # The database/API is unavailable. Only a replicated value on the promoted node can answer this read.
        until(lambda: feature("client", member) == [200, expected], "surviving worker and promoted cache", timeout=15)
        stack.compose("start", "api-gate")
        redis("cache-replica", "DEL", key)
        until(lambda: feature("client", member) == [200, expected] and bool(redis("cache-replica", "GET", key)), "refill from Cosmos")
        stack.compose("stop", "-t", "1", "redis")
        assert feature("client", member) == [200, expected]
        stack.compose("stop", "-t", "1", "api-gate")
        until(lambda: feature("client", member)[0] == 502, "both data paths unavailable")
        stack.compose("unpause", "cache-primary")
        until(lambda: "role:slave" in redis("cache-primary", "INFO", "replication"), "old primary rejoined as replica")
        stack.compose("start", "api-gate", "redis", "web")
        until(lambda: feature("client", member) == [200, expected], "workload recovery")
        print("Verified two serving workers, Redis replication and automatic Sentinel promotion, continued TLS reads after worker loss, cache refill, origin fallback and recovery.")
    finally:
        stack.compose("unpause", "cache-primary", check=False)
        stack.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--openssl", default="openssl")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as scratch:
        exercise(Path(scratch), args.openssl)
