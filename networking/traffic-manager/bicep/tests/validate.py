"""Evaluate both gateway configurations and replay a DNS cache timeline without network traffic."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
SUB = "00000000-0000-0000-0000-000000000001"


def replay(profile):
    """Model one probe observer and a TTL-respecting recursive DNS cache."""
    monitor = profile["monitorConfig"]
    assert (monitor["protocol"], monitor["port"], monitor["path"]) == ("HTTPS", 8443, "/ready")
    assert monitor["intervalInSeconds"] == 30 and monitor["toleratedNumberOfFailures"] == 3
    assert profile["trafficRoutingMethod"] == "Priority" and profile["dnsConfig"]["ttl"] == 45
    endpoints = sorted(profile["endpoints"], key=lambda ep: ep["properties"]["priority"])
    assert len(endpoints) == 2
    for priority, (endpoint, region) in enumerate(zip(endpoints, ("east", "west")), start=1):
        props = endpoint["properties"]
        assert props["targetResourceId"] == f"/subscriptions/{SUB}/resourceGroups/{region}/providers/Microsoft.Network/publicIPAddresses/{region}-pip"
        assert (props["priority"], props["weight"], props["endpointStatus"]) == (priority, 100, "Enabled")
        assert props["customHeaders"] == [{"name": "Host", "value": "shop.example.org"}]

    failures = {ep["name"]: 0 for ep in endpoints}
    primary, secondary = failures

    def eligible():
        healthy = [name for name, count in failures.items() if count <= monitor["toleratedNumberOfFailures"]]
        return healthy or list(failures)  # Traffic Manager considers all enabled endpoints when all are degraded.

    cached, expires = None, 0

    def query(time):
        nonlocal cached, expires
        if time >= expires:
            cached, expires = eligible()[0], time + profile["dnsConfig"]["ttl"]
        return cached

    for time in (30, 60, 90, 120):
        failures[primary] += 1
        if time == 90:
            assert query(time) == primary
    assert eligible() == [secondary]
    assert query(120) == primary and query(135) == secondary
    failures[primary] = 0  # A successful probe at t=150.
    assert query(150) == secondary and query(180) == primary
    failures[primary] = failures[secondary] = 4
    assert set(eligible()) == {primary, secondary}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bicep", default="bicep")
    args = parser.parse_args()
    fixture = (ROOT / "bicep/gateway-origins.bicepparam").read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as tmp:
        folder = Path(tmp)
        for variant in ("bicep", "AVM_Bicep"):
            shutil.copyfile(ROOT / variant / "main.bicep", folder / "main.bicep")
            default = "using 'main.bicep'\n"
            for name, params in (("default", default), ("standard", default + "param appServiceSku = 'S1'\n"), ("gateways", fixture)):
                path = folder / f"{name}.bicepparam"
                path.write_text(params, encoding="utf-8")
                subprocess.run([args.bicep, "snapshot", str(path), "--mode", "overwrite", "--location", "eastus2",
                                "--resource-group", "rg-test", "--subscription-id", SUB], check=True)
                snapshot = json.loads(path.with_suffix(".snapshot.json").read_text(encoding="utf-8-sig"))
                assert not snapshot["diagnostics"], snapshot["diagnostics"]
                resources = snapshot["predictedResources"]
                apps = [r for r in resources if r["type"].lower().startswith("microsoft.web/")]
                profile, = [r["properties"] for r in resources if r["type"].lower().endswith("/trafficmanagerprofiles")]
                if name == "gateways":
                    assert not apps
                    replay(profile)
                else:
                    assert len(apps) == 4
                    assert all("/sites/" in e["properties"]["targetResourceId"] for e in profile["endpoints"])
                    plans = [r for r in apps if r["type"].lower().endswith("/serverfarms")]
                    assert len(plans) == 2
                    expected = ("S1", "Standard") if name == "standard" else ("B1", "Basic")
                    assert all((plan["sku"]["name"], plan["sku"]["tier"]) == expected for plan in plans)
    print("Six deployment snapshots and both gateway failover, cache expiry and recovery timelines passed.")


if __name__ == "__main__":
    main()
