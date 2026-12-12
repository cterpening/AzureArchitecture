"""Send a DNS query over TCP or UDP or an HTTPS request using normal hostname validation."""
import http.client
import json
import secrets
import socket
import ssl
import struct
import sys

def dns(host, transport):
    ident=secrets.randbits(16)
    body=struct.pack(">6H",ident,256,1,0,0,0)
    for label in host.split("."):
        body+=bytes([len(label)])+label.encode()
    body+=b"\x00\x00\x01\x00\x01"
    with socket.socket(socket.AF_INET,socket.SOCK_STREAM if transport=="tcp" else socket.SOCK_DGRAM) as s:
        s.settimeout(2)
        s.connect(("172.27.16.53",53))
        if transport=="tcp":
            s.sendall(struct.pack(">H",len(body))+body)
            with s.makefile("rb") as reader:
                packet=reader.read(struct.unpack(">H",reader.read(2))[0])
        else:
            s.send(body)
            packet=s.recv(4096)
    check,flags,questions,answers,_,_=struct.unpack_from(">6H",packet)
    assert check==ident and questions==1
    def name_at(offset,depth=0):
        assert depth<10
        labels=[]
        while packet[offset]:
            size=packet[offset]
            if size & 0xc0:
                label,_=name_at(((size & 0x3f)<<8)+packet[offset+1],depth+1)
                return ".".join(labels+[label]),offset+2
            labels.append(packet[offset+1:offset+1+size].decode())
            offset+=1+size
        return ".".join(labels),offset+1
    _,offset=name_at(12)
    offset+=4
    records=[]
    for _ in range(answers):
        owner,offset=name_at(offset)
        typ,_,_,length=struct.unpack_from(">HHIH",packet,offset)
        offset+=10
        if typ in [1,5]:
            value=socket.inet_ntoa(packet[offset:offset+length]) if typ==1 else name_at(offset)[0]
            records.append([owner,typ,value])
        offset+=length
    return [flags & 15,records]

def get(host,path):
    context=ssl.create_default_context(cafile="/ca.crt")
    connection=http.client.HTTPSConnection(host,443,timeout=14,context=context)
    try:
        connection.request("GET",path)
        response=connection.getresponse()
        return [response.status,response.read().decode()]
    finally:
        connection.close()

mode,first,second=sys.argv[1:]
print(json.dumps(dns(first,second) if mode=="dns" else get(first,second)))
