#!/usr/bin/env python3
"""
Event Generator for Azure Stream Analytics Demo

This script generates and sends sample IoT device events to Azure Event Hubs
for processing by Azure Stream Analytics.

Usage:
    python send_events.py --connection-string "<connection-string>" [options]

Requirements:
    pip install azure-eventhub
"""

import argparse
import json
import random
import time
from datetime import datetime, timezone
from azure.eventhub import EventHubProducerClient, EventData

# Sample device IDs
DEVICE_IDS = [
    "device-001", "device-002", "device-003", "device-004", "device-005",
    "device-006", "device-007", "device-008", "device-009", "device-010"
]

# Event types with their value ranges
EVENT_TYPES = {
    "Temperature": (60.0, 85.0),
    "Humidity": (30.0, 70.0),
    "Pressure": (980.0, 1020.0),
    "Vibration": (0.0, 10.0),
    "Power": (100.0, 500.0)
}

# Locations
LOCATIONS = [
    {"latitude": 47.6062, "longitude": -122.3321, "city": "Seattle"},
    {"latitude": 40.7128, "longitude": -74.0060, "city": "New York"},
    {"latitude": 34.0522, "longitude": -118.2437, "city": "Los Angeles"},
    {"latitude": 41.8781, "longitude": -87.6298, "city": "Chicago"},
    {"latitude": 29.7604, "longitude": -95.3698, "city": "Houston"}
]


def generate_event(device_id: str, event_type: str) -> dict:
    """Generate a single event with random data."""
    min_val, max_val = EVENT_TYPES[event_type]
    value = round(random.uniform(min_val, max_val), 2)
    location = random.choice(LOCATIONS)
    
    return {
        "EventId": f"evt-{int(time.time() * 1000)}-{random.randint(1000, 9999)}",
        "EventType": event_type,
        "DeviceId": device_id,
        "Value": value,
        "Unit": get_unit(event_type),
        "Timestamp": datetime.now(timezone.utc).isoformat(),
        "Location": {
            "Latitude": location["latitude"],
            "Longitude": location["longitude"],
            "City": location["city"]
        },
        "Metadata": {
            "Source": "IoT Sensor",
            "Version": "1.0",
            "Quality": random.choice(["Good", "Fair", "Excellent"])
        }
    }


def get_unit(event_type: str) -> str:
    """Get the unit for an event type."""
    units = {
        "Temperature": "Fahrenheit",
        "Humidity": "Percent",
        "Pressure": "hPa",
        "Vibration": "mm/s",
        "Power": "Watts"
    }
    return units.get(event_type, "Unknown")


def send_events(connection_string: str, num_events: int, batch_size: int, 
                delay: float, verbose: bool):
    """Send events to Event Hub."""
    if batch_size <= 0 or num_events < 0:
        raise ValueError("Batch size must be positive and event count must be non-negative")
    producer = EventHubProducerClient.from_connection_string(
        conn_str=connection_string
    )
    
    print(f"Starting event generation...")
    print(f"Target: {num_events} events")
    print(f"Batch size: {batch_size}")
    print(f"Delay between batches: {delay}s")
    print("-" * 60)
    
    events_sent = 0
    batches_sent = 0
    
    try:
        while events_sent < num_events:
            # Create a batch
            event_data_batch = producer.create_batch()
            batch_count = 0
            
            # Add events to the batch
            for _ in range(min(batch_size, num_events - events_sent)):
                device_id = random.choice(DEVICE_IDS)
                event_type = random.choice(list(EVENT_TYPES.keys()))
                event = generate_event(device_id, event_type)
                
                # Convert to JSON and add to batch
                event_data = EventData(json.dumps(event))
                try:
                    event_data_batch.add(event_data)
                    batch_count += 1
                    
                    if verbose:
                        print(f"  [{event['EventId']}] {event['DeviceId']} - "
                              f"{event['EventType']}: {event['Value']} {event['Unit']}")
                except ValueError:
                    # Batch is full, send it
                    if not batch_count:
                        raise ValueError("One event is too large for an empty Event Hubs batch")
                    break
            
            # Send the batch
            if batch_count > 0:
                producer.send_batch(event_data_batch)
                events_sent += batch_count
                batches_sent += 1
                
                print(f"Batch {batches_sent}: Sent {batch_count} events "
                      f"(Total: {events_sent}/{num_events})")
                
                # Delay before next batch
                if events_sent < num_events and delay > 0:
                    time.sleep(delay)
    
    except KeyboardInterrupt:
        print("\nInterrupted by user")
    finally:
        producer.close()
        print("-" * 60)
        print(f"Completed: {events_sent} events sent in {batches_sent} batches")


def continuous_mode(connection_string: str, rate: int, verbose: bool):
    """Send events continuously at a specified rate."""
    producer = EventHubProducerClient.from_connection_string(
        conn_str=connection_string
    )
    
    print(f"Starting continuous event generation...")
    print(f"Rate: {rate} events/second")
    print("Press Ctrl+C to stop")
    print("-" * 60)
    
    events_sent = 0
    delay = 1.0 / rate if rate > 0 else 0
    
    try:
        while True:
            device_id = random.choice(DEVICE_IDS)
            event_type = random.choice(list(EVENT_TYPES.keys()))
            event = generate_event(device_id, event_type)
            
            # Send single event
            event_data_batch = producer.create_batch()
            event_data_batch.add(EventData(json.dumps(event)))
            producer.send_batch(event_data_batch)
            
            events_sent += 1
            
            if verbose or events_sent % 100 == 0:
                print(f"[{events_sent}] {event['DeviceId']} - "
                      f"{event['EventType']}: {event['Value']} {event['Unit']}")
            
            if delay > 0:
                time.sleep(delay)
    
    except KeyboardInterrupt:
        print("\nStopped by user")
    finally:
        producer.close()
        print("-" * 60)
        print(f"Total events sent: {events_sent}")


def main():
    parser = argparse.ArgumentParser(
        description="Generate and send events to Azure Event Hubs"
    )
    parser.add_argument(
        "--connection-string",
        required=True,
        help="Event Hub connection string"
    )
    parser.add_argument(
        "--num-events",
        type=int,
        default=1000,
        help="Number of events to send (default: 1000)"
    )
    parser.add_argument(
        "--batch-size",
        type=int,
        default=100,
        help="Number of events per batch (default: 100)"
    )
    parser.add_argument(
        "--delay",
        type=float,
        default=1.0,
        help="Delay between batches in seconds (default: 1.0)"
    )
    parser.add_argument(
        "--continuous",
        action="store_true",
        help="Run in continuous mode"
    )
    parser.add_argument(
        "--rate",
        type=int,
        default=10,
        help="Events per second in continuous mode (default: 10)"
    )
    parser.add_argument(
        "--verbose",
        action="store_true",
        help="Print each event"
    )
    
    args = parser.parse_args()
    
    if args.continuous:
        continuous_mode(args.connection_string, args.rate, args.verbose)
    else:
        send_events(
            args.connection_string,
            args.num_events,
            args.batch_size,
            args.delay,
            args.verbose
        )


if __name__ == "__main__":
    main()

# Made with Bob
