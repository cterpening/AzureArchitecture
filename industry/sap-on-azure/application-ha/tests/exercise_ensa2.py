"""Use Pacemaker to schedule separate ASCS/ERS stacks, fence their failed owner and recover both services."""

import argparse
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from render_ensa2 import render


def exercise(image, work, product="s4hana"):
    data = json.loads((ROOT / "tests/cluster.json").read_text())
    profile = json.loads((ROOT / (product + ".tfvars.json")).read_text())
    sid = profile["sap_sid"]
    application = profile["sap_application"]
    data.update(
        product=product,
        sid=sid,
        ers_ip=application["ers_vip"],
        web_ip=application["web_vip"],
        shared_export=application["shared_export"],
    )
    for i, node in enumerate(data["nodes"]):
        node["hostname"] = f"ascs-{sid.lower()}-{i}{profile['site_code']}"
        node["vm_name"] = f"vm-ascs-{sid.lower()}-{i}-{profile['environment']}"
    render(data, work)
    sid = data["sid"]
    defaults = (work / "default.pfl.fragment").read_text()
    assert (
        f"enq/serverhost = {sid.lower()}ascs" in defaults
        and f"enq/replicatorport = 39{data['ers_instance']}" in defaults
    )
    assert (
        f"PROT=HTTPS,PORT=43{data['ascs_instance']}"
        in (work / "message-server.pfl.fragment").read_text()
    )
    assert (
        f"MSSPORT=43{data['ascs_instance']}, SSL_ENCRYPT=2, CONFIG_PROTOCOL=https"
        in (work / "web-dispatcher.pfl.fragment").read_text()
    )
    a, b = [n["hostname"] for n in data["nodes"]]
    body = ET.parse(work / "cluster.xml")
    expected = {
        "ascs": ("ASCS00", data["ascs_ip"], "62100"),
        "ers": ("ERS01", data["ers_ip"], "62101"),
    }
    for k, (instance, ip, port) in expected.items():
        resource = body.find(f".//group[@id='{k}-group']")
        assert [r.get("type") for r in resource.findall("primitive")] == [
            "Filesystem",
            "IPaddr2",
            "azure-lb",
            "SAPInstance",
        ]
        assert (
            resource.find(".//nvpair[@name='device']").get("value")
            == data["shared_export"] + "/instances/" + instance
        )
        assert (
            resource.find(".//nvpair[@name='ip']").get("value") == ip
            and resource.find(".//nvpair[@name='port']").get("value") == port
        )
    assert (
        body.find(".//primitive[@id='ers-sap']//nvpair[@name='IS_ERS']").get("value")
        == "true"
    )
    body.find(".//nvpair[@name='maintenance-mode']").set("value", "false")
    body.write(work / "ready.xml", encoding="utf-8")

    def call(*cmd):
        result = subprocess.run(
            [
                "docker",
                "run",
                "--rm",
                "--network",
                "none",
                "--mount",
                f"type=bind,source={work},target=/work",
                image,
                *cmd,
            ],
            text=True,
            capture_output=True,
        )
        assert result.returncode == 0, result.stdout + result.stderr
        return result.stdout + result.stderr

    def run(src, dst, *actions):
        return call(
            "crm_simulate",
            "--xml-file",
            "/work/" + src + ".xml",
            "--simulate",
            "--save-output",
            "/work/" + dst + ".xml",
            "--save-graph",
            "/work/" + dst + "-graph.xml",
            *actions,
        )

    initial = run(
        "ready", "online", "--node-up", a, "--node-up", b, "--quorum", "1"
    ).split("Revised Cluster Status:")[-1]

    def owner(status, agent):
        line = next(s for s in status.splitlines() if agent in s and "Started" in s)
        return line.split()[-1]

    first = owner(initial, "ascs-sap")
    second = owner(initial, "ers-sap")
    assert {first, second} == {a, b}
    call("crm_verify", "--xml-file", "/work/online.xml")
    result = run("online", "takeover", "--node-fail", first).split(
        "Revised Cluster Status:"
    )[-1]
    assert all(
        owner(result, k) == second
        for k in ("ascs-files", "ascs-ip", "ascs-probe", "ascs-sap", "ers-sap")
    )
    deps = {}
    ops = {}
    for syn in ET.parse(work / "takeover-graph.xml").findall("synapse"):
        action = syn.find("action_set/*")
        key = action.get("id")
        deps[key] = {i.get("id") for i in syn.findall("inputs/trigger/*")}
        ops[action.get("operation_key")] = key
    fence = ops["stonith-" + first + "-reboot"]

    def predecessors(key):
        pending = list(deps[key])
        seen = set()
        while pending:
            node = pending.pop()
            if node not in seen:
                seen.add(node)
                pending.extend(deps.get(node, ()))
        return seen

    assert fence in predecessors(ops["ascs-sap_start_0"])
    print(
        "Pacemaker verified distinct healthy ASCS/ERS owners, fencing before ASCS recovery, mounted instance files and both service endpoints on the survivor."
    )


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--image", default="sap-hana-pacemaker:local")
    p.add_argument("--product", choices=["s4hana", "bw4hana"], default="s4hana")
    args = p.parse_args()
    with tempfile.TemporaryDirectory() as work:
        exercise(args.image, Path(work), args.product)
