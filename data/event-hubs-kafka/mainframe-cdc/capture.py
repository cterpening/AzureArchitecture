"""Read an isolated partition from Azure Event Hubs and advance the durable acceptance state."""
import argparse
import json
from pathlib import Path
import re

from store import State


def consume(consumer, topic, state, parse, last_offset):
    from confluent_kafka import TopicPartition
    consumer.assign([TopicPartition(topic,0,state.next)])
    while state.next <= last_offset:
        message = consumer.poll(30)
        if message is None:
            raise TimeoutError("No record available at the requested pilot offset.")
        if message.error():
            raise RuntimeError(str(message.error()))
        if message.topic() != topic or message.partition() != 0:
            raise ValueError("Unexpected source partition.")
        state.apply(message.offset(), message.value(), parse)
    return {"nextOffset":state.next, "accounts":state.accounts()}


if __name__ == "__main__":
    from azure.identity import DefaultAzureCredential
    from confluent_kafka import Consumer
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("namespace",help="Azure Event Hubs namespace name")
    parser.add_argument("topic",choices=["qlik-pilot","precisely-pilot"])
    parser.add_argument("--layout",type=Path,help="Reviewed Precisely native JSON field mapping")
    parser.add_argument("generation", help="Unique vendor task and full-load generation")
    parser.add_argument("state",type=Path)
    parser.add_argument("last_offset",type=int)
    parser.add_argument("--first-offset",type=int,default=0)
    args=parser.parse_args()
    if not re.fullmatch("[a-z0-9-]+",args.namespace):
        parser.error("Use an Azure Event Hubs namespace name.")
    binding = "/".join([args.namespace+".servicebus.windows.net", args.topic, args.generation])
    if args.topic == "precisely-pilot":
        if args.layout is None:
            parser.error("Provide the reviewed native layout for the Precisely pilot.")
        from hashlib import sha256
        from precisely.message import decoder
        layout = json.loads(args.layout.read_text(encoding="utf-8"))
        parse = decoder(layout)
        binding += "/" + sha256(json.dumps(layout, sort_keys=True).encode()).hexdigest()
    else:
        if args.layout is not None:
            parser.error("--layout applies to the Precisely pilot.")
        from qlik.message import parse
    host=args.namespace+".servicebus.windows.net"
    credential=DefaultAzureCredential()
    def oauth(_):
        token=credential.get_token("https://"+host+"/.default")
        return token.token,token.expires_on
    reader=Consumer({"bootstrap.servers":host+":9093","group.id":"mainframe-pilot-witness","enable.auto.commit":False,
                     "auto.offset.reset":"error","security.protocol":"SASL_SSL","sasl.mechanism":"OAUTHBEARER","oauth_cb":oauth})
    state=State(args.state,binding,args.first_offset)
    try:
        result = consume(reader, args.topic, state, parse, args.last_offset)
        if args.topic == "precisely-pilot":
            result["binding"] = binding
        print(json.dumps(result, sort_keys=True))
    finally:
        state.db.close()
        reader.close()
        credential.close()
