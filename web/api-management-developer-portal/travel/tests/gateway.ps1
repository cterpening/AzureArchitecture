# Execute the deployed APIM C# expressions with loopback requests and an HTTP SOAP backend.
param([Parameter(Mandatory)][int]$Port, [Parameter(Mandatory)][uri]$LegacyUrl)
$ErrorActionPreference = 'Stop'
if (-not $LegacyUrl.IsLoopback) { throw 'The local fixture requires a loopback backend.' }
$travelRoot = Split-Path -Parent $PSScriptRoot
[xml]$policy = Get-Content -Raw (Join-Path $travelRoot 'policy.xml')
$api = Get-Content -Raw (Join-Path $travelRoot 'api.json') | ConvertFrom-Json -AsHashtable
$schema = $api.components.schemas.Booking | ConvertTo-Json -Depth 12 -Compress
$inbound = $policy.policies.inbound
function Get-Body([string]$Expression) {
    if (-not $Expression.StartsWith('@{') -or -not $Expression.EndsWith('}')) { throw 'Expected a C# policy block.' }
    return $Expression.Substring(2, $Expression.Length - 3)
}
$journeyCode = Get-Body $inbound.SelectSingleNode("set-variable[@name='validJourney']").GetAttribute('value')
$soapCode = Get-Body $inbound.SelectSingleNode('send-request/set-body').InnerText
$confirmationCode = Get-Body $inbound.SelectSingleNode("set-variable[@name='confirmation']").GetAttribute('value')
$code = @"
using System;
using System.Collections.Generic;
using System.Text.RegularExpressions;
using System.Xml.Linq;
using Newtonsoft.Json.Linq;
public class PolicyBody {
    public string Text;
    public T As<T>(bool preserveContent = false) {
        return typeof(T) == typeof(JObject) ? (T)(object)JObject.Parse(Text) : (T)(object)Text;
    }
}
public interface IResponse { int StatusCode { get; } PolicyBody Body { get; } }
public class Message : IResponse {
    public int StatusCode { get; set; }
    public PolicyBody Body { get; set; }
    public Message(int status, string text) { StatusCode=status; Body=new PolicyBody{Text=text}; }
}
public class Variables : Dictionary<string,object> {
    public T GetValueOrDefault<T>(string key) { return ContainsKey(key) ? (T)this[key] : default(T); }
}
public class PolicyContext {
    public Message Request;
    public Variables Variables = new Variables();
    public PolicyContext(string request) { Request=new Message(0,request); }
}
public static class TravelPolicy {
    public static bool Valid(PolicyContext context) { $journeyCode }
    public static string Soap(PolicyContext context) { $soapCode }
    public static string Confirmation(PolicyContext context) { $confirmationCode }
}
"@
$references = @(Get-ChildItem -LiteralPath (Join-Path $PSHOME 'ref') -Filter '*.dll' | ForEach-Object FullName)
$references += [Newtonsoft.Json.Linq.JObject].Assembly.Location
# PowerShell bundles Newtonsoft.Json against an earlier compatible System.Runtime.
Add-Type -TypeDefinition $code -ReferencedAssemblies $references -CompilerOptions '/nowarn:1701'
$client = [Net.Http.HttpClient]::new()
$client.Timeout = [TimeSpan]::FromSeconds(5)
$listener = [Net.HttpListener]::new()
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
[Console]::WriteLine('READY')
try {
    while ($listener.IsListening) {
        $connection = $listener.GetContext()
        $response = $connection.Response
        try {
            if ($connection.Request.HttpMethod -ne 'POST' -or $connection.Request.Url.AbsolutePath -ne '/travel/v1/bookings') {
                $response.StatusCode = 404
                continue
            }
            $reader = [IO.StreamReader]::new($connection.Request.InputStream)
            try { $raw = $reader.ReadToEnd() } finally { $reader.Dispose() }
            $context = [PolicyContext]::new($raw)
            $valid = $false
            if ($connection.Request.ContentType -like 'application/json*' -and [Text.Encoding]::UTF8.GetByteCount($raw) -le 4096) {
                try { $valid = (Test-Json -Json $raw -Schema $schema -ErrorAction Stop) -and [TravelPolicy]::Valid($context) } catch { $valid = $false }
            }
            if (-not $valid) {
                $response.StatusCode = 400
                continue
            }
            $request = [Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Post, $LegacyUrl)
            try {
                $request.Content = [Net.Http.StringContent]::new([TravelPolicy]::Soap($context), [Text.Encoding]::UTF8, 'text/xml')
                $request.Headers.TryAddWithoutValidation('SOAPAction', $inbound.SelectSingleNode("send-request/set-header[@name='SOAPAction']/value").InnerText) | Out-Null
                $legacy = $client.Send($request)
                try {
                    $body = $legacy.Content.ReadAsStringAsync().GetAwaiter().GetResult()
                    $context.Variables['legacy'] = [Message]::new([int]$legacy.StatusCode, $body)
                } finally { $legacy.Dispose() }
            } catch [Net.Http.HttpRequestException] { } finally { $request.Dispose() }
            $confirmation = [TravelPolicy]::Confirmation($context)
            if ([string]::IsNullOrEmpty($confirmation)) {
                $response.StatusCode = 502
                continue
            }
            $response.StatusCode = 200
            $response.ContentType = 'application/json'
            $bytes = [Text.Encoding]::UTF8.GetBytes($confirmation)
            $response.OutputStream.Write($bytes, 0, $bytes.Length)
        } finally { $response.Close() }
    }
} finally {
    $listener.Close()
    $client.Dispose()
}
