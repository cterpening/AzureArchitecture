"""A private Apache Kafka KRaft broker for the two vendor protocol trials."""
from contextlib import contextmanager
import os
import socket
import subprocess
import time
from uuid import uuid4

from confluent_kafka import Producer, Consumer
from confluent_kafka.admin import AdminClient, NewTopic


@contextmanager
def broker(topic):
    name="mainframe-kafka-"+uuid4().hex[:8]
    with socket.socket() as sock:
        sock.bind(("127.0.0.1",0))
        port=sock.getsockname()[1]
    endpoint=f"127.0.0.1:{port}"
    settings={"KAFKA_NODE_ID":"1","KAFKA_PROCESS_ROLES":"broker,controller","KAFKA_LISTENERS":"PLAINTEXT://:9092,CONTROLLER://:9093",
              "KAFKA_ADVERTISED_LISTENERS":"PLAINTEXT://"+endpoint,"KAFKA_CONTROLLER_LISTENER_NAMES":"CONTROLLER",
              "KAFKA_INTER_BROKER_LISTENER_NAME":"PLAINTEXT","KAFKA_LISTENER_SECURITY_PROTOCOL_MAP":"PLAINTEXT:PLAINTEXT,CONTROLLER:PLAINTEXT",
              "KAFKA_CONTROLLER_QUORUM_VOTERS":"1@127.0.0.1:9093","KAFKA_OFFSETS_TOPIC_REPLICATION_FACTOR":"1",
              "KAFKA_TRANSACTION_STATE_LOG_REPLICATION_FACTOR":"1","KAFKA_TRANSACTION_STATE_LOG_MIN_ISR":"1"}
    args=["docker","run","-d","--name",name,"-p",f"127.0.0.1:{port}:9092"]
    for k,v in settings.items(): args.extend(["-e",k+"="+v])
    args.append(os.getenv("KAFKA_IMAGE","apache/kafka:4.1.1"))
    try:
        subprocess.run(args,check=True,capture_output=True,timeout=240)
        end=time.monotonic()+100
        configuration={"bootstrap.servers":endpoint,"log_level":0}
        admin=AdminClient(configuration)
        while time.monotonic()<end:
            try:
                if admin.list_topics(timeout=2).brokers: break
            except Exception:
                time.sleep(.4)
        else: raise TimeoutError("Kafka broker did not become ready.")
        admin.create_topics([NewTopic(topic,num_partitions=1,replication_factor=1)])[topic].result(30)
        producer=Producer(configuration)
        def publish(events):
            for event in events: producer.produce(topic,partition=0,value=event)
            assert producer.flush(20)==0
        def new_reader():
            return Consumer(dict(configuration,**{"group.id":"pilot-proof","enable.auto.commit":False,"auto.offset.reset":"error"}))
        yield publish,new_reader
    finally:
        subprocess.run(["docker","rm","-f","-v",name],capture_output=True,timeout=120)
