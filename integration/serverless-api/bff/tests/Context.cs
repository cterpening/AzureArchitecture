using System;
using System.Linq;
using System.Collections.Generic;
using System.Security.Cryptography;
using Newtonsoft.Json.Linq;

public class RequestValues : Dictionary<string,string> {
    public string GetValueOrDefault(string key, string fallback) { return TryGetValue(key, out var value) ? value : fallback; }
}
public class Address { public RequestValues Query = new RequestValues(); }
public class GatewayRequest { public Address Url = new Address(); public RequestValues Headers = new RequestValues(); }
public class GatewayBody {
    public string Json;
    public T As<T>(bool preserveContent=false) { return Newtonsoft.Json.JsonConvert.DeserializeObject<T>(Json); }
}
public class IResponse { public int StatusCode; public GatewayBody Body; }
public class GatewayContext {
    public GatewayRequest Request = new GatewayRequest();
    public Dictionary<string,object> Variables = new Dictionary<string,object>();
    public GatewayContext(JObject message) {
        foreach(var p in ((JObject)message["headers"]).Properties()) Request.Headers[p.Name]=(string)p.Value;
        foreach(var p in ((JObject)message["query"]).Properties()) Request.Url.Query[p.Name]=(string)p.Value;
        foreach(var p in ((JObject)message["variables"]).Properties()) {
            if(p.Value.Type==JTokenType.Integer) Variables[p.Name]=(int)p.Value;
            else if(p.Value.Type==JTokenType.Object) Variables[p.Name]=new IResponse {
                StatusCode=(int)p.Value["status"], Body=new GatewayBody { Json=(string)p.Value["content"] }};
            else Variables[p.Name]=(string)p.Value;
        }
    }
}
public static class PolicyCrypto {
    private static byte[] Transform(byte[] data, string algorithm, byte[] key, byte[] iv, bool encrypt) {
        if(algorithm!="Aes") throw new ArgumentException("Unsupported algorithm in fixture");
        using(var aes=Aes.Create()) {
            aes.Mode=CipherMode.CBC;
            aes.Padding=PaddingMode.PKCS7;
            using(var transform=encrypt ? aes.CreateEncryptor(key,iv) : aes.CreateDecryptor(key,iv))
                return transform.TransformFinalBlock(data,0,data.Length);
        }
    }
    public static byte[] Encrypt(this byte[] data,string alg,byte[] key,byte[] iv) { return Transform(data,alg,key,iv,true); }
    public static byte[] Decrypt(this byte[] data,string alg,byte[] key,byte[] iv) { return Transform(data,alg,key,iv,false); }
}
