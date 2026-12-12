"""Exercise static virtual-hub routes, the shipped inspection rules and two live eBGP paths."""
import argparse
from contextlib import ExitStack
import ipaddress
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import uuid

ROOT=Path(__file__).resolve().parents[1]
HOSTS={"a":"10.0.0.4","b":"10.0.0.132","remote":"10.2.0.4","office":"172.16.0.8","internet":"198.51.100.8"}
WIRES={"a":("hub1","a"),"b":("hub1","b"),"backbone":("hub1","hub3"),"remote":("hub3","remote"),
       "security":("hub1","nva"),"internet":("nva","internet"),"primary":("hub1","office"),"backup":("hub1","office")}

def docker(*args,stdin=None,check=True):
    result=subprocess.run(["docker",*args],input=stdin,text=True,capture_output=True)
    if check and result.returncode:
        raise RuntimeError("docker "+str(args[:6])+": "+result.stderr[-900:]+result.stdout[-300:])
    return result

def until(fn,label,seconds=65):
    deadline=time.monotonic()+seconds
    error=None
    while time.monotonic()<deadline:
        try:
            if fn(): return
        except (RuntimeError,ValueError) as exc:
            error=exc
        time.sleep(0.8)
    raise AssertionError(label) from error

def exercise(work,stack,args):
    label="scale-wan-"+uuid.uuid4().hex[:8]
    cidrs=list(ipaddress.ip_network(args.fixture_cidr).subnets(new_prefix=29))
    if len(cidrs)<len(WIRES): raise ValueError("Reserve at least eight /29 wires.")
    shutil.copyfile(ROOT/"tests/tls_service.py",work/"tls_service.py")
    (work/"policy.nft").write_bytes((ROOT/"inspection.nft").read_text().replace("__WORKLOAD__","10.0.0.0/16").encode())
    subprocess.run([args.openssl,"req","-x509","-newkey","rsa:2048","-nodes","-days","1","-subj","/CN=route.example.test","-addext",
                    "subjectAltName=DNS:route.example.test","-keyout","test.key","-out","test.crt"],cwd=work,capture_output=True,check=True)
    nodes={n:label+"-"+n for ends in WIRES.values() for n in ends}
    nets={w:label+"-"+w for w in WIRES}
    for i,wire in enumerate(WIRES):
        docker("network","create","--subnet",str(cidrs[i]),"--opt","com.docker.network.bridge.enable_ip_masquerade=false",nets[wire])
        stack.callback(docker,"network","rm",nets[wire],check=False)
    addr={}
    devices={}
    def exe(node,*cmd,check=True):
        return docker("exec","-i",nodes[node],*cmd,check=check)
    for node,container in nodes.items():
        wires=[w for w,ends in WIRES.items() if node in ends]
        router=node in ["hub1","office"]
        flags=["--cap-add","SYS_ADMIN","--ulimit","nofile=8192:8192"] if router else []
        image=args.bgp_image if router and args.bgp_image else args.image
        docker("run","-d","--name",container,"--network",nets[wires[0]],"--cap-add","NET_ADMIN",*flags,
               "--sysctl","net.ipv4.ip_forward=1","--sysctl","net.ipv4.conf.all.rp_filter=0","--sysctl","net.ipv4.conf.default.rp_filter=0",
               "--sysctl","net.ipv4.conf.all.send_redirects=0","--sysctl","net.ipv4.conf.default.send_redirects=0",
               "--mount",f"type=bind,source={work},target=/lab,readonly",image,"sleep","infinity")
        stack.callback(docker,"rm","-f",container,check=False)
        for wire in wires[1:]:
            docker("network","connect",nets[wire],container)
        addresses=json.loads(docker("inspect",container).stdout)[0]["NetworkSettings"]["Networks"]
        addr[node]={w:addresses[nets[w]]["IPAddress"] for w in wires}
        interfaces=json.loads(exe(node,"ip","-j","addr").stdout)
        devices[node]={w:next(eth["ifname"] for eth in interfaces if any(v.get("local")==ip for v in eth["addr_info"])) for w,ip in addr[node].items()}
        exe(node,"ip","route","del","default")
        if node in HOSTS:
            exe(node,"ip","addr","add",HOSTS[node]+"/32","dev","lo")
            for port in [443,8081]:
                docker("exec","-d",container,"python3","/lab/tls_service.py","serve",node,str(port))
    def route(node,dest,wire,table="main"):
        other=next(n for n in WIRES[wire] if n!=node)
        exe(node,"ip","route","add",dest,"via",addr[other][wire],"dev",devices[node][wire],"onlink","table",table)
    for node in ["a","b","remote"]:
        route(node,"default",node)
    for node in ["a","b"]:
        route("hub1",HOSTS[node]+"/32",node)
        route("hub1",HOSTS[node]+"/32",node,"110")
        exe("hub1","ip","rule","add","pref",str(90 if node=="a" else 91),"iif",devices["hub1"][node],"table","110")
    route("hub1","10.2.0.0/16","backbone")
    route("hub1","10.2.0.0/16","backbone","110")
    route("hub1","172.16.0.0/16","security","110")
    route("hub1","default","security","110")
    route("hub1","10.0.0.0/16","security","120")
    for i,wire in enumerate(["primary","backup"]):
        exe("hub1","ip","rule","add","pref",str(95+i),"iif",devices["hub1"][wire],"table","120")
    route("hub3","10.0.0.0/16","backbone")
    route("hub3",HOSTS["remote"]+"/32","remote")
    route("nva","172.16.0.0/16","security")
    route("nva","10.0.0.0/16","security")
    route("nva",HOSTS["internet"]+"/32","internet")
    exe("nva","nft","-f","/lab/policy.nft")
    exe("nva","nft","-f","/lab/policy.nft")
    for node,other,asn,peer_as,prefix in [("hub1","office",65001,65020,"10.0.0.0/16"),("office","hub1",65020,65001,"172.16.0.0/16")]:
        exe(node,"ip","route","add","blackhole",prefix,"metric","999")
        config=["router bgp "+str(asn)," bgp router-id 192.0.2."+("1" if node=="hub1" else "2")," no bgp ebgp-requires-policy"]
        for wire in ["primary","backup"]:
            ip=addr[other][wire]
            config += [f" neighbor {ip} remote-as {peer_as}",f" neighbor {ip} timers 1 3"]
        config += [" address-family ipv4 unicast",f"  network {prefix}"]
        for wire,weight in [("primary",200),("backup",100)]:
            config += [f"  neighbor {addr[other][wire]} weight {weight}"]
        config += [" exit-address-family","exit"]
        (work/(node+".conf")).write_bytes(("\n".join(config)+"\n").encode())
        exe(node,"sh","-ec","mkdir -p /run/frr; chown frr:frr /run/frr; /usr/lib/frr/zebra -d; /usr/lib/frr/bgpd -d")
        exe(node,"vtysh","-f","/lab/"+node+".conf")
    def best(node,prefix):
        data=json.loads(exe(node,"vtysh","-c","show bgp ipv4 unicast "+prefix+" json").stdout)
        return next((p["nexthops"][0]["ip"] for p in data.get("paths",[]) if p.get("bestpath",{}).get("overall")),None)
    def path(wire):
        return best("hub1","172.16.0.0/16")==addr["office"][wire] and best("office","10.0.0.0/16")==addr["hub1"][wire]
    def fetch(src,dst,port=443,allowed=True):
        result=exe(src,"python3","/lab/tls_service.py","get",HOSTS[src],HOSTS[dst],str(port),check=False)
        if not allowed:
            assert result.returncode and "timed out" in result.stderr.lower(),result.stderr
            return
        assert result.returncode==0,result.stderr
        response=json.loads(result.stdout)
        assert response=={"peer":addr["nva"]["internet"] if dst=="internet" else HOSTS[src],"service":dst},response
    def counters():
        report=json.loads(exe("nva","nft","-j","list","chain","inet","vwan_inspection","forward").stdout)
        return sum(expr["counter"]["packets"] for r in report["nftables"] if "rule" in r for expr in r["rule"]["expr"] if "counter" in expr)
    until(lambda:path("primary"),"both primary circuit paths")
    before=counters()
    fetch("a","b")
    fetch("a","remote")
    fetch("remote","a")
    assert counters()==before,"spoke traffic traversed a security NVA"
    fetch("a","office")
    fetch("office","a")
    fetch("a","internet")
    fetch("a","office",8081,False)
    assert counters()>before
    # Shut down the real eBGP session and let zebra install the surviving peer's route.
    peer=addr["office"]["primary"]
    exe("hub1","vtysh","-c","configure terminal","-c","router bgp 65001","-c",f"neighbor {peer} shutdown")
    until(lambda:path("backup"),"backup circuit after primary peer withdrawal")
    before=counters()
    fetch("a","office")
    fetch("office","a")
    assert counters()>before
    before=counters()
    fetch("a","remote")
    assert counters()==before
    exe("hub1","vtysh","-c","configure terminal","-c","router bgp 65001","-c",f"no neighbor {peer} shutdown")
    until(lambda:path("primary"),"preferred circuit after peer recovery")
    fetch("a","office")
    print("Verified direct local and inter-hub spoke HTTPS, local branch inspection both ways, denied port, Internet SNAT and real dual-eBGP circuit withdrawal and recovery.")

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--image",default="massive-vwan-routing:local")
    p.add_argument("--bgp-image",help="Optional FRR/Python/iproute2 image for the BGP peers")
    p.add_argument("--openssl",default="openssl")
    p.add_argument("--fixture-cidr",default="198.18.101.0/24",help="Free local range for disposable Docker wires.")
    args=p.parse_args()
    with tempfile.TemporaryDirectory() as tmp,ExitStack() as stack:
        exercise(Path(tmp),stack,args)
