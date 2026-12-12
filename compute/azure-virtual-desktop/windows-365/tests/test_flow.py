"""Exercise the Graph HTTP API contract, health transitions, retries and the Cloud PC HTTPS probe."""
from datetime import datetime, timedelta, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import ipaddress
import ssl
import sys
import tempfile
import threading
import unittest
from urllib.parse import parse_qs, urlparse

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import NameOID


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from cloud_pc import Graph, configure, deployment_lock, verify_pc
from host_probe import probe


SUB = "00000000-0000-0000-0000-000000000001"
GROUP = "00000000-0000-0000-0000-000000000002"
RG = f"/subscriptions/{SUB}/resourceGroups/cloud"
VNET = RG + "/providers/Microsoft.Network/virtualNetworks/vnet-cloud-pc"
NET = {"subscriptionId": SUB, "resourceGroupId": RG, "virtualNetworkId": VNET, "subnetId": VNET + "/subnets/snet-cloud-pc"}


def certificate(folder):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "localhost")])
    now = datetime.now(timezone.utc)
    cert = (x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(key.public_key()).serial_number(2)
            .not_valid_before(now - timedelta(minutes=1)).not_valid_after(now + timedelta(days=1))
            .add_extension(x509.SubjectAlternativeName([x509.DNSName("localhost"), x509.IPAddress(ipaddress.ip_address("127.0.0.1"))]), False)
            .add_extension(x509.BasicConstraints(ca=True, path_length=None), True).sign(key, hashes.SHA256()))
    pem = folder / "tls.pem"
    pem.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    secret = folder / "tls.key"
    secret.write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
    return str(pem), str(secret)


class Endpoint(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def respond(self, status, body=None):
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        if body is not None:
            self.wfile.write(json.dumps(body).encode())

    def dispatch(self):
        parsed = urlparse(self.path)
        if parsed.path == "/internal/pilot":
            assert "Authorization" not in self.headers
            return self.respond(200, {"service": "private pilot"})
        assert self.headers["Authorization"] == "Bearer fixture"
        version, prefix, collection, *rest = parsed.path.strip("/").replace("deviceManagement/virtualEndpoint", "windows365").split("/")
        assert prefix == "windows365"
        state = self.server.state
        args = parse_qs(parsed.query)
        if self.command == "POST":
            assert version == "v1.0"
            body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            state["writes"].append((collection, rest, body))
            if rest == ["policy", "assign"]:
                assert body["assignments"] == [{"target": {"@odata.type": "microsoft.graph.cloudPcManagementGroupAssignmentTarget", "groupId": GROUP}}]
                state["assignments"] = body["assignments"]
                return self.respond(204)
            if collection == "onPremisesConnections":
                assert body == {**NET, "displayName": "Pilot", "connectionType": "azureADJoin"}
                key = "anc"
            else:
                assert collection == "provisioningPolicies"
                assert body["domainJoinConfigurations"] == [{"domainJoinType": "azureADJoin", "onPremisesConnectionId": "anc"}]
                assert body["imageType"] == "gallery" and body["enableSingleSignOn"] and body["imageId"] == "win11"
                key = "policy"
            state[collection] = {"id": key, **body}
            return self.respond(201, state[collection])
        if collection == "galleryImages":
            assert version == "v1.0" and rest == ["win11"]
            return self.respond(200, {"id": "win11", "status": state["image"]})
        if collection == "cloudPCs":
            assert version == "beta" and "statusDetail" in args["$select"][0].split(",")
            if state["pc"] == "waiting":
                state["pc"] = "provisioning"
                return self.respond(200, {"value": []})
            status = state["pc"]
            if status == "provisioning":
                state["pc"] = "provisioned"
            return self.respond(200, {"value": [{"id": "pc", "provisioningPolicyId": "policy",
                                      "userPrincipalName": "pilot@example.test", "status": status}]})
        assert version == "v1.0"
        if rest and "$expand" in args:
            return self.respond(200, {"assignments": state["assignments"]})
        if rest and "healthCheckStatus" in args.get("$select", [""])[0]:
            health = state["health"]
            if len(health) > 1:
                status = health.pop(0)
            else:
                status = health[0]
            return self.respond(200, {"healthCheckStatus": status, "healthCheckStatusDetail": {"details": []}})
        if rest:
            return self.respond(200, state[collection])
        if "page" not in args:
            return self.respond(200, {"value": [], "@odata.nextLink": self.server.base + "/v1.0/deviceManagement/virtualEndpoint/" + collection + "?page=2"})
        return self.respond(200, {"value": [state[collection]] if collection in state else []})

    do_GET = do_POST = dispatch


class Workflow(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        cls.ca, key = certificate(Path(cls.temp.name))
        cls.server = ThreadingHTTPServer(("127.0.0.1", 0), Endpoint)
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(cls.ca, key)
        cls.server.socket = context.wrap_socket(cls.server.socket, server_side=True)
        cls.server.base = "https://127.0.0.1:" + str(cls.server.server_port)
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown()
        cls.server.server_close()
        cls.thread.join()
        cls.temp.cleanup()

    def setUp(self):
        self.state = {"writes": [], "health": ["pending", "running", "passed"], "pc": "waiting", "assignments": [], "image": "supported"}
        self.server.state = self.state
        self.graph = Graph("fixture")
        self.graph.endpoint = self.server.base + "/v1.0/deviceManagement/virtualEndpoint/"
        self.graph.session.verify = self.ca
        self.beta = Graph("fixture", beta=True)
        self.beta.endpoint = self.graph.endpoint.replace("/v1.0/", "/beta/")
        self.beta.session.verify = self.ca

    def deploy(self, group=None):
        return configure(self.graph, NET, "Pilot", "win11", group, timeout=10, interval=0)

    def test_provision_and_probe(self):
        self.assertEqual(self.deploy()["healthCheckStatus"], "passed")
        self.assertEqual(len(self.state["writes"]), 2)
        self.deploy(GROUP)
        self.deploy(GROUP)
        self.assertEqual(len(self.state["writes"]), 3)
        self.assertEqual(verify_pc(self.beta, "policy", "PILOT@example.test", timeout=10, interval=0)["status"], "provisioned")
        self.assertEqual(probe(self.server.base + "/internal/pilot", 200, ca=self.ca)["httpsStatus"], 200)
        with self.assertRaisesRegex(RuntimeError, "expected"):
            probe(self.server.base + "/internal/pilot", 403, ca=self.ca)

    def test_resume_failed_health_and_reject_drift(self):
        self.state["health"] = ["failed"]
        with self.assertRaisesRegex(RuntimeError, "health is failed"):
            self.deploy(GROUP)
        self.assertEqual(len(self.state["writes"]), 1)
        self.state["health"] = ["informational"]
        self.assertEqual(self.deploy()["healthCheckStatus"], "informational")
        self.state["provisioningPolicies"]["imageId"] = "different"
        with self.assertRaisesRegex(ValueError, "different configuration"):
            self.deploy(GROUP)
        self.assertEqual(len(self.state["writes"]), 2)

    def test_assignment_and_image_boundaries(self):
        self.deploy()
        self.state["assignments"] = [{"target": {"groupId": SUB}}]
        with self.assertRaisesRegex(ValueError, "different group"):
            self.deploy(GROUP)
        self.state["image"] = "notSupported"
        with self.assertRaisesRegex(ValueError, "image is unavailable"):
            self.deploy()
        self.assertEqual(len(self.state["writes"]), 2)

    def test_concurrent_local_runs(self):
        with deployment_lock("unit-test-policy"):
            with self.assertRaisesRegex(RuntimeError, "Another local deployment"):
                with deployment_lock("unit-test-policy"):
                    self.fail("A second writer entered")
        with deployment_lock("unit-test-policy"):
            pass

    def test_failed_cloud_pc_and_deadline(self):
        self.state["pc"] = "failed"
        with self.assertRaisesRegex(RuntimeError, "Cloud PC is failed"):
            verify_pc(self.beta, "policy", "pilot@example.test", timeout=0, interval=0)
        with self.assertRaises(TimeoutError):
            verify_pc(self.beta, "another-policy", "pilot@example.test", timeout=0, interval=0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
