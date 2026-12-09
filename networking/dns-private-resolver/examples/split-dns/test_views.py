"""Exercise DNS request/response parsing with independent loopback UDP servers."""
import socketserver
import threading
import unittest

import dns.message
import dns.rrset

from verify_views import verify

HOST = "orders.example.org."
EDGE = "edge-123.z01.azurefd.net."
IP = "172.20.10.8"


class Responder(socketserver.BaseRequestHandler):
    def handle(self):
        data, sock = self.request
        response = dns.message.make_response(dns.message.from_wire(data))
        response.set_rcode(self.server.rcode)
        response.answer.extend(dns.rrset.from_text(owner, 300, "IN", kind, *values)
                               for owner, kind, values in self.server.records)
        sock.sendto(response.to_wire(), self.client_address)


class Views(unittest.TestCase):
    def server(self, records, rcode=0):
        server = socketserver.UDPServer(("127.0.0.1", 0), Responder)
        server.records, server.rcode = records, rcode
        worker = threading.Thread(target=server.serve_forever, kwargs={"poll_interval": 0.01}, daemon=True)
        worker.start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        return server.server_address[1]

    def check(self, public, private):
        verify(HOST.upper(), EDGE, IP, "127.0.0.1", "127.0.0.1", public, private)

    def test_separate_views_with_recursive_edge_address(self):
        self.check(self.server([(HOST, "CNAME", [EDGE]), (EDGE, "A", ["192.0.2.8"])]),
                   self.server([(HOST, "A", [IP])]))

    def test_public_answer_must_not_disclose_private_address(self):
        with self.assertRaisesRegex(ValueError, "public answer"):
            self.check(self.server([(HOST, "A", [IP])]), self.server([]))

    def test_private_view_rejects_fallback_and_mixed_addresses(self):
        public = self.server([(HOST, "CNAME", [EDGE])])
        for records in [[(HOST, "CNAME", [EDGE])], [(HOST, "A", [IP, "192.0.2.8"])]]:
            with self.subTest(records=records), self.assertRaisesRegex(ValueError, "private answer"):
                self.check(public, self.server(records))

    def test_missing_or_failed_view(self):
        with self.assertRaisesRegex(ValueError, "NXDOMAIN"):
            self.check(self.server([], 3), self.server([]))


if __name__ == "__main__":
    unittest.main()
