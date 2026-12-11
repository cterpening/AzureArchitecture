"""Exercise the Atlas half of the Bicep deployment with MongoDB's Azure resource shapes."""
from copy import deepcopy
from pathlib import Path
import sys
import unittest
from urllib.parse import quote, unquote

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from atlas import bind, discovery, prepare

PROJECT = "64b000000000000000000001"
SERVICE = "64b000000000000000000002"
ARM = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/"
LINK = ARM+"atlas/providers/Microsoft.Network/privateLinkServices/pls_"+SERVICE
ENDPOINT = ARM+"client/providers/Microsoft.Network/privateEndpoints/pe-retail"
ROOT = f"groups/{PROJECT}"
IP = "10.5.1.9"
TAGS = {"Workload":"retail","ManagedBy":"Bicep"}


class Fixture:
    def __init__(self):
        self.allow = []
        self.cluster = None
        self.service = None
        self.binding = None
        self.calls = []
        self.cluster_reads = 0

    def request(self, method, path, value=None):
        self.calls.append((method,path))
        if method == "GET" and path == ROOT + "/accessList?itemsPerPage=1":
            return 200, {"results":self.allow[:1], "totalCount":len(self.allow)}
        if method == "GET" and path == ROOT+"/clusters/retail-db":
            self.cluster_reads += 1
            if not self.cluster:
                return 404, {}
            record = deepcopy(self.cluster)
            record["stateName"] = "CREATING" if self.cluster_reads == 2 else "IDLE"
            record["connectionStrings"] = {"standardSrv":"mongodb+srv://retail.fixture.mongodb.net",
                    "privateEndpoint":[{"srvConnectionString":"mongodb+srv://retail-pl-0.fixture.mongodb.net",
                                       "endpoints":[{"providerName":"AZURE","endpointId":ENDPOINT}]}]}
            return 200, record
        if method == "POST" and path == ROOT+"/clusters":
            self.cluster = deepcopy(value)
            return 201, {}
        services = ROOT+"/privateEndpoint/AZURE/endpointService"
        if method == "GET" and path == services:
            return 200, [self.service] if self.service else []
        if method == "POST" and path == ROOT+"/privateEndpoint/endpointService":
            assert value == {"providerName":"AZURE","region":"eastus2"}
            self.service = {"id":SERVICE,"regionName":"US_EAST_2","status":"WAITING_FOR_USER",
                            "privateLinkServiceResourceId":LINK,"privateLinkServiceName":"pls_"+SERVICE}
            return 200, self.service
        if method == "GET" and path == services+"/"+SERVICE:
            return 200,self.service
        endpoint = services+"/"+SERVICE+"/endpoint"
        if method == "GET" and path == endpoint+"/"+quote(ENDPOINT,safe=""):
            assert unquote(path[len(endpoint)+1:]) == ENDPOINT
            return (200,self.binding) if self.binding else (404,{})
        if method == "POST" and path == endpoint:
            assert value == {"cloudProvider":"AZURE","id":ENDPOINT,"privateEndpointIPAddress":IP}
            self.binding = {"privateEndpointResourceId":ENDPOINT,"privateEndpointIPAddress":IP,"status":"AVAILABLE"}
            return 200,self.binding
        raise AssertionError((method,path,value))


class AtlasTest(unittest.TestCase):
    def test_all_three_phases_and_restart(self):
        api = Fixture()
        for _ in range(2):
            settings=prepare(PROJECT,"retail-db","eastus2",TAGS,api.request,lambda _:None)
            receipt=bind(settings,ENDPOINT,IP,LINK,api.request,lambda _:None)
            self.assertEqual(discovery(receipt,api.request),{"privateSrv":"mongodb+srv://retail-pl-0.fixture.mongodb.net",
                             "publicSrv":"mongodb+srv://retail.fixture.mongodb.net","endpointIp":IP})
        self.assertEqual(sum(method=="POST" for method,_ in api.calls),3)
        config, = api.cluster["replicationSpecs"][0]["regionConfigs"]
        self.assertEqual(config["electableSpecs"],{"instanceSize":"M10","nodeCount":3})
        self.assertTrue(api.cluster["pitEnabled"] and api.cluster["backupEnabled"])

    def test_project_and_drift(self):
        api=Fixture()
        api.allow=[{"ipAddress":"198.51.100.1"}]
        with self.assertRaisesRegex(ValueError,"empty"):
            prepare(PROJECT,"retail-db","eastus2",TAGS,api.request)
        self.assertFalse(any(m=="POST" for m,_ in api.calls))
        api.allow=[]
        settings=prepare(PROJECT,"retail-db","eastus2",TAGS,api.request,lambda _:None)
        with self.assertRaisesRegex(ValueError,"different Atlas service"):
            bind(settings,ENDPOINT,IP,LINK+"other",api.request)
        with self.assertRaisesRegex(ValueError,"private IPv4"):
            bind(settings,ENDPOINT,"8.8.8.8",LINK,api.request)
        api.cluster["replicationSpecs"][0]["regionConfigs"][0]["electableSpecs"]["nodeCount"]=5
        with self.assertRaisesRegex(ValueError,"nodes"):
            prepare(PROJECT,"retail-db","eastus2",TAGS,api.request,lambda _:None)


if __name__=="__main__":
    unittest.main()
