from pathlib import Path
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import send_events


class EventBatches(unittest.TestCase):
    @patch.object(send_events.EventHubProducerClient, "from_connection_string")
    def test_partial_final_batch_and_close(self, connect):
        producer = connect.return_value
        send_events.send_events("unused", 5, 2, 0, False)
        self.assertEqual(producer.send_batch.call_count, 3)
        self.assertEqual(producer.create_batch.return_value.add.call_count, 5)
        producer.close.assert_called_once()

    @patch.object(send_events.EventHubProducerClient, "from_connection_string")
    def test_oversized_event_and_invalid_batch_size(self, connect):
        with self.assertRaises(ValueError):
            send_events.send_events("unused", 1, 0, 0, False)
        connect.assert_not_called()
        producer = connect.return_value
        producer.create_batch.return_value.add.side_effect = ValueError("full")
        with self.assertRaisesRegex(ValueError, "too large"):
            send_events.send_events("unused", 1, 1, 0, False)
        producer.send_batch.assert_not_called()
        producer.close.assert_called_once()
