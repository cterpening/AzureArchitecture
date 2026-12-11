"""Stand up a local CA/DNS fixture and verify authenticated MongoDB from the allowed network."""
from datetime import datetime, timezone, timedelta
import os
from pathlib import Path
import socket
import sys
import time
from uuid import uuid4

from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.x509.oid import ExtendedKeyUsageOID, NameOID
from dnslib import A, QTYPE, RR, SRV
from dnslib.server import BaseResolver, DNSServer
import dns.resolver
from pymongo import MongoClient
from pymongo.errors import OperationFailure, ServerSelectionTimeoutError
from verify_client import probe

CERTS = Path("/certs")
SEED = "cluster-pl-0.fixture.mongodb.net"
TARGET = "pl-eastus2.fixture.mongodb.net"
URI = "mongodb+srv://" + SEED


def certificates():
    now = datetime.now(timezone.utc)
    authority = rsa.generate_private_key(public_exponent=65537,key_size=2048)
    name = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME,"Local Atlas fixture CA")])
    ca = (x509.CertificateBuilder().subject_name(name).issuer_name(name).public_key(authority.public_key())
          .serial_number(x509.random_serial_number()).not_valid_before(now-timedelta(minutes=5)).not_valid_after(now+timedelta(days=1))
          .add_extension(x509.BasicConstraints(ca=True,path_length=0),critical=True).sign(authority,hashes.SHA256()))
    key = rsa.generate_private_key(public_exponent=65537,key_size=2048)
    server = x509.Name([x509.NameAttribute(NameOID.COMMON_NAME,TARGET)])
    cert = (x509.CertificateBuilder().subject_name(server).issuer_name(name).public_key(key.public_key())
            .serial_number(x509.random_serial_number()).not_valid_before(now-timedelta(minutes=5)).not_valid_after(now+timedelta(days=1))
            .add_extension(x509.SubjectAlternativeName([x509.DNSName(TARGET),x509.DNSName("localhost")]),critical=False)
            .add_extension(x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH,ExtendedKeyUsageOID.CLIENT_AUTH]),critical=False)
            .sign(authority,hashes.SHA256()))
    pem = serialization.Encoding.PEM
    (CERTS/"ca.crt").write_bytes(ca.public_bytes(pem))
    (CERTS/"mongo.pem").write_bytes(key.private_bytes(pem,serialization.PrivateFormat.TraditionalOpenSSL,
                                                       serialization.NoEncryption()) + cert.public_bytes(pem))
    os.chown(CERTS/"mongo.pem",999,999)
    os.chmod(CERTS/"mongo.pem",0o400)


class Records(BaseResolver):
    def resolve(self,request,handler):
        answer = request.reply()
        host = str(request.q.qname).lower().rstrip(".")
        typ = request.q.qtype
        if host=="_mongodb._tcp."+SEED and typ==QTYPE.SRV:
            answer.add_answer(RR(request.q.qname,typ,ttl=1,rdata=SRV(0,1,27017,TARGET+".")))
        if host==TARGET and typ==QTYPE.A:
            answer.add_answer(RR(request.q.qname,typ,ttl=1,rdata=A(socket.gethostbyname("mongo"))))
        return answer


def main(mode):
    if mode=="certs":
        certificates()
    elif mode=="dns":
        DNSServer(Records(),port=53,address="0.0.0.0").start()
    elif mode=="private":
        resolver = dns.resolver.Resolver(configure=False)
        resolver.nameservers=[socket.gethostbyname("dns")]
        dns.resolver.default_resolver=resolver
        client = MongoClient(TARGET,27017,username="fixtureAdmin",password=os.environ["ADMIN_PW"],tls=True,
                             tlsCAFile=str(CERTS/"ca.crt"),authSource="admin",serverSelectionTimeoutMS=5000)
        for _ in range(30):
            try:
                client.admin.command("ping")
                break
            except (OperationFailure,ServerSelectionTimeoutError):
                time.sleep(1)
        client.admin.command("createUser","probe",pwd=os.environ["ATLAS_MONGO_PASSWORD"],roles=[{"db":"retail","role":"readWrite"}])
        uid=str(uuid4())
        endpoint=socket.gethostbyname("mongo")
        for _ in range(2):
            result=probe(URI,"retail",uid,endpoint_ip=endpoint,ca=str(CERTS/"ca.crt"))
        assert client.retail.atlas_private_probe.count_documents({})==1
        try:
            probe(URI,"unrelated",uid,endpoint_ip=endpoint,ca=str(CERTS/"ca.crt"))
        except OperationFailure as err:
            assert err.code==13
        else:
            raise AssertionError("Database rights exceed the selected database.")
        try:
            probe(URI,"retail",uid,endpoint_ip="192.0.2.1",ca=str(CERTS/"ca.crt"))
        except ValueError as err:
            assert "SRV targets" in str(err)
        else:
            raise AssertionError("Accepted the wrong private endpoint address.")
        print(f"Private SRV and TLS verified; repeat returned one document; unrelated database denied. {result}")
        client.close()
    elif mode=="outside":
        try:
            socket.create_connection((os.environ["PRIVATE_IP"],27017),timeout=3).close()
        except OSError:
            print("Separate client network could not open the private MongoDB socket.")
        else:
            raise AssertionError("Isolated network reached the private endpoint.")
    else:
        raise ValueError("Unknown fixture mode.")


if __name__=="__main__":
    main(sys.argv[1])
