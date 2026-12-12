"""Check commit-pinned Arc Flux delivery and dependency ordering in both Azure templates."""
import argparse
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT.parents[1]/"scripts"/"avm-bicep-batches"))
from check import build,snapshot


def check(cli):
    commit = "0123456789"*4
    config = {"repository":"https://github.com/example/dispatch","commit":commit,"path":"./releases/plant","namespace":"plant-delivery"}
    with TemporaryDirectory() as tmp:
        for variant in ("bicep","AVM_Bicep"):
            arm = Path(tmp)/(variant+".json")
            build(cli,ROOT/variant/"main.bicep",arm)
            for enabled in (False,True):
                params = {"projectName":"dispatch","environment":"test","location":"eastus2","owner":"operations","costCenter":"CC-100"}
                if enabled:
                    params["adaptiveDelivery"] = config
                resources = snapshot(cli,arm,params,variant+str(enabled),tenant_id="00000000-0000-0000-0000-000000000001")["predictedResources"]
                flux = [r for r in resources if r["type"].lower().endswith("/fluxconfigurations")]
                if not enabled:
                    assert not flux
                    continue
                r, = flux
                props = r["properties"]
                assert props["scope"] == "namespace" and props["namespace"] == "plant-delivery"
                assert props["gitRepository"]["repositoryRef"] == {"commit":commit}
                platform, app = (props["kustomizations"][n] for n in ("platform","application"))
                assert not platform["prune"] and not app["prune"]
                assert app["dependsOn"] == [{"kustomizationName":"platform"}] and app["path"].endswith("/application")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bicep",default="bicep")
    check(parser.parse_args().bicep)
    print("Four native and AVM Arc release profiles passed.")
