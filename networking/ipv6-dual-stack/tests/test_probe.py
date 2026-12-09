import importlib.util
import socket
from pathlib import Path
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("probe", Path(__file__).resolve().parents[1] / "probe.py")
probe = importlib.util.module_from_spec(spec)
spec.loader.exec_module(probe)


class OneByteSocket(socket.socket):
    def recv(self, size, flags=0):
        return super().recv(min(size, 1), flags)

    def recv_into(self, buffer, size=0, flags=0):
        return super().recv_into(buffer, 1, flags)


class ProbeTests(unittest.TestCase):
    def test_reads_the_ssh_prefix_across_socket_writes(self):
        for chunks, expected in (([b"S", b"S", b"H", b"-2.0"], True), ([b"SS"], False), ([b"HTTP"], False)):
            with self.subTest(chunks=chunks):
                pair, server = socket.socketpair()
                client = OneByteSocket(fileno=pair.detach())
                with server:
                    for chunk in chunks:
                        server.sendall(chunk)
                with patch.object(socket, "create_connection", return_value=client) as connect:
                    self.assertEqual(probe.check("fd00::a"), expected)
                    connect.assert_called_once_with(("fd00::a", 22), timeout=3)

    def test_unavailable_peer_returns_false(self):
        with patch.object(socket, "create_connection", side_effect=TimeoutError):
            self.assertFalse(probe.check("10.0.0.10"))
