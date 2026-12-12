"use strict"
const http = require("node:http")

async function managedToken(resource) {
  const url = new URL(process.env.IDENTITY_ENDPOINT)
  url.searchParams.set("api-version","2019-08-01")
  url.searchParams.set("resource", resource)
  const response = await fetch(url, {headers: {"X-IDENTITY-HEADER": process.env.IDENTITY_HEADER}, signal: AbortSignal.timeout(4000)})
  if (!response.ok) throw new Error("Identity unavailable")
  return (await response.json()).access_token
}

async function dependencies() {
  const checks = [
    ["https://storage.azure.com/", "https://"+process.env.BLOB_HOST+"/?comp=list&maxresults=1", {"x-ms-version":"2021-12-02"}],
    ["https://vault.azure.net", "https://"+process.env.VAULT_HOST+"/secrets?api-version=7.4&maxresults=1", {}]
  ]
  await Promise.all(checks.map(async ([aud,url,headers]) => {
    const result = await fetch(url, {headers: {...headers, Authorization: "Bearer "+await managedToken(aud)}, redirect:"error", signal:AbortSignal.timeout(6000)})
    if (!result.ok) throw new Error("Private dependency unavailable")
    await result.body.cancel()
  }))
}

http.createServer(async (req,res) => {
  const reply = (code,data) => {res.writeHead(code,{"Content-Type":"application/json","Cache-Control":"no-store"}); res.end(JSON.stringify(data))}
  if (req.method !== "GET") return reply(405,{error:"Method unavailable"})
  if (req.url === "/") return reply(200,{service:"private-multitenant-app"})
  if (req.url !== "/dependencies") return reply(404,{error:"Unknown path"})
  try {await dependencies(); reply(200,{blob:"reachable",vault:"reachable"})}
  catch {reply(503,{error:"Private dependency unavailable"})}
}).listen(Number(process.env.PORT || 8080))
