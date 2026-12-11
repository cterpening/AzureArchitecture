"""Verify an endpoint-specific Atlas SRV record, TLS, authentication, and idempotent writes."""
import argparse
from ipaddress import ip_address
import json
import os
import re
from uuid import UUID

import dns.resolver
from pymongo import MongoClient
from pymongo.errors import ServerSelectionTimeoutError
from pymongo.read_concern import ReadConcern
from pymongo.write_concern import WriteConcern


def seed_name(uri):
    match = re.fullmatch(r"mongodb\+srv://([a-zA-Z0-9.-]+\.mongodb\.net)/?", uri)
    if not match:
        raise ValueError("Supply an Atlas-provided credential-free SRV connection string.")
    return match[1].lower()


def targets(uri):
    host = seed_name(uri)
    peers = []
    for record in dns.resolver.resolve("_mongodb._tcp." + host, "SRV"):
        target = str(record.target).rstrip(".").lower()
        if not target.endswith("." + host.split(".",1)[1]):
            raise ValueError("Atlas SRV target escaped its parent DNS domain.")
        addresses = set()
        for kind in ("A","AAAA"):
            try:
                records = dns.resolver.resolve(target, kind)
            except dns.resolver.NoAnswer:
                continue
            addresses.update(ip_address(r.address) for r in records)
        if not addresses:
            raise ValueError("Empty Atlas endpoint address set.")
        peers.append((target,record.port,addresses))
    if not peers:
        raise ValueError("No MongoDB SRV records.")
    return peers


def probe(uri, database, run_id, *, endpoint_ip=None, expect_public_denial=False, ca=None):
    if not re.fullmatch("[A-Za-z][A-Za-z0-9_]{0,62}", database):
        raise ValueError("Invalid acceptance database name.")
    run_id = str(UUID(run_id))
    if bool(endpoint_ip) == expect_public_denial:
        raise ValueError("Select one private endpoint IP or a public denial check.")
    peers = targets(uri)
    if expect_public_denial:
        if any(not addr.is_global for _,_,ips in peers for addr in ips):
            raise ValueError("Public negative control requires public DNS addresses.")
    else:
        expected = ip_address(endpoint_ip)
        if not expected.is_private or any(ips != {expected} for _,_,ips in peers):
            raise ValueError("Private SRV targets did not resolve exclusively to the deployed endpoint IP.")
    opts = dict(username=os.environ["ATLAS_MONGO_USER"], password=os.environ["ATLAS_MONGO_PASSWORD"],
                authSource="admin", tls=True, serverSelectionTimeoutMS=7000, connectTimeoutMS=3000)
    if ca:
        opts["tlsCAFile"] = ca
    with MongoClient(uri, **opts) as client:
        if expect_public_denial:
            try:
                client.admin.command("ping")
            except ServerSelectionTimeoutError as error:
                # A certificate, credential or DNS failure is inconclusive for a network control.
                detail = str(error).lower()
                if any(x in detail for x in ("certificate","authentication","name resolution","no address associated")):
                    raise RuntimeError("Public probe failed at a different control.") from error
                return {"publicReachable":False,"srvTargets":len(peers)}
            raise RuntimeError("The public connection accepted a client.")
        collection = client.get_database(database).get_collection("atlas_private_probe", write_concern=WriteConcern("majority"),
                                                                 read_concern=ReadConcern("majority"))
        row = {"_id":run_id, "test":"azure-private-link"}
        collection.update_one({"_id":run_id}, {"$setOnInsert":row}, upsert=True)
        if collection.find_one({"_id":run_id}) != row:
            raise ValueError("Private authenticated read did not return the expected record.")
        return {"privateReadWrite":True,"srvTargets":len(peers),"endpointIp":endpoint_ip,"runId":run_id}


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--srv",required=True)
    cli.add_argument("--database",required=True)
    cli.add_argument("--run-id",required=True)
    cli.add_argument("--ca")
    mode = cli.add_mutually_exclusive_group(required=True)
    mode.add_argument("--endpoint-ip")
    mode.add_argument("--expect-public-denial",action="store_true")
    args = cli.parse_args()
    print(json.dumps(probe(args.srv,args.database,args.run_id,endpoint_ip=args.endpoint_ip,
                           expect_public_denial=args.expect_public_denial,ca=args.ca)))
