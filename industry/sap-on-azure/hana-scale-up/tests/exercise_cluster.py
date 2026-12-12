"""Run the production CIB through the real Pacemaker scheduler, including fencing and a blocked promotion."""

import argparse
import copy
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from render_cluster import render
from configure_hsr import commands


def run(image, work):
    inventory = json.loads((ROOT / "example.json").read_text())
    render({"hana_cluster": {"value": inventory}}, work)
    a, b = (n["hostname"] for n in inventory["nodes"])
    assert commands(inventory, a, "enable-primary")[0][1:] == [
        "-sr_enable",
        "--name=PRIMARY",
    ]
    registration = commands(inventory, b, "register-secondary")
    assert (
        registration[0][-1] == "stop"
        and registration[2][-1] == "start"
        and "--remoteHost=" + a in registration[1]
    )
    try:
        commands(inventory, a, "register-secondary")
    except ValueError:
        pass
    else:
        raise AssertionError("Accepted secondary registration on the primary")

    def call(*args):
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
                *args,
            ],
            capture_output=True,
            text=True,
        )
        if result.returncode:
            raise RuntimeError(result.stdout + result.stderr)
        return result.stdout + result.stderr

    def schedule(source, name, *opts):
        return call(
            "crm_simulate",
            "--xml-file",
            "/work/" + source + ".xml",
            "--simulate",
            "--save-output",
            "/work/" + name + ".xml",
            "--save-graph",
            "/work/" + name + "-graph.xml",
            *opts,
        )

    body = ET.parse(work / "cluster.xml")
    cfg = body.find("configuration")
    assert cfg.find(".//nvpair[@name='maintenance-mode']").get("value") == "true"
    assert cfg.find(".//nvpair[@name='stonith-enabled']").get("value") == "true"
    assert cfg.find(".//nvpair[@name='pcmk_host_map']").get("value") == ";".join(
        n["hostname"] + ":" + n["vm_name"] for n in inventory["nodes"]
    )
    cfg.find(".//nvpair[@name='maintenance-mode']").set("value", "false")
    body.write(work / "released.xml", encoding="utf-8")
    # Model online membership, then the promotion scores normally supplied by the licensed SUSE agents.
    cold = schedule("released", "cold", "--node-up", a, "--node-up", b, "--quorum", "1")
    assert "Promoted: [" not in cold and "azure-probe" in cold
    call("crm_verify", "--xml-file", "/work/cold.xml")

    def scored(path, value):
        body = ET.parse(work / "cold.xml")
        for host, score in ((a, 150), (b, value)):
            node = body.find(f".//node_state[@uname='{host}']")
            attrs = node.find("transient_attributes")
            if attrs is None:
                attrs = ET.SubElement(node, "transient_attributes", id=node.get("id"))
            bucket = attrs.find("instance_attributes")
            if bucket is None:
                bucket = ET.SubElement(
                    attrs, "instance_attributes", id="scores-" + host
                )
            ET.SubElement(
                bucket,
                "nvpair",
                id="score-" + host,
                name="master-hana-controller",
                value=str(score),
            )
        body.write(work / (path + ".xml"), encoding="utf-8")

    scored("synchronized", 100)
    before = schedule("synchronized", "primary")
    assert f"Promoted: [ {a} ]" in before
    after = schedule("primary", "after", "--node-fail", a)
    assert f"Promoted: [ {b} ]" in after
    transitions = {}
    for syn in ET.parse(work / "after-graph.xml").findall("synapse"):
        action = syn.find("action_set/*")
        transitions[action.get("id")] = (
            action,
            {x.get("id") for x in syn.findall("inputs/trigger/*")},
        )

    def action(op, node):
        return next(
            (identifier, deps)
            for identifier, (elem, deps) in transitions.items()
            if elem.get("operation_key") == op and elem.get("on_node") == node
        )

    fence, _ = action(f"stonith-{a}-reboot", a)
    _, deps = action("hana-controller_promote_0", b)
    assert fence in deps, "Promotion must wait for the failed primary's fencing action."
    action("hana-vip_start_0", b)
    action("azure-probe_start_0", b)
    scored("stale", "-INFINITY")
    schedule("stale", "stale-primary")
    denied = schedule("stale-primary", "stale-lost", "--node-fail", a).split(
        "Revised Cluster Status:"
    )[-1]
    assert "Promoted: [" not in denied
    assert all(
        "Stopped" in next(line for line in denied.splitlines() if identifier in line)
        for identifier in ("hana-vip", "azure-probe")
    )
    for field, value in (
        ("probe_port", 62501),
        ("virtual_ip", inventory["nodes"][0]["address"]),
    ):
        bad = copy.deepcopy(inventory)
        bad[field] = value
        try:
            render(bad, work)
        except ValueError:
            continue
        raise AssertionError("Accepted invalid cluster inventory for " + field)
    print(
        "Pacemaker verified both live memberships, no promotion without a score, fencing before a synchronized takeover, VIP/probe movement and refusal to promote an ineligible secondary."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--image", default="sap-hana-pacemaker:local")
    parser.add_argument("--built", action="store_true")
    args = parser.parse_args()
    if not args.built:
        subprocess.run(
            ["docker", "build", "-t", args.image, str(ROOT / "tests")], check=True
        )
    with tempfile.TemporaryDirectory() as work:
        run(args.image, Path(work))
