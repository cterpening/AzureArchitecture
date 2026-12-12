"use strict"
const crypto = require("node:crypto")
const http = require("node:http")
const https = require("node:https")
const fs = require("node:fs")

function sign(subject, audience) {
  const body = Buffer.from(JSON.stringify({sub: subject, aud: audience})).toString("base64url")
  return body + "." + crypto.createHmac("sha256", process.env.SIGNER).update(body).digest("base64url")
}
function verified(raw, audience) {
  const [payload, hmac] = (raw || "").split(".")
  if (!payload || !hmac) return null
  const expected = crypto.createHmac("sha256", process.env.SIGNER).update(payload).digest("base64url")
  if (expected.length !== hmac.length || !crypto.timingSafeEqual(Buffer.from(hmac), Buffer.from(expected))) return null
  const body = JSON.parse(Buffer.from(payload, "base64url"))
  return body.aud === audience ? body.sub : null
}
if (process.env.FIXTURE_ROLE === "identity") {
  http.createServer((req, res) => {
    const uri = new URL(req.url, "http://localhost")
    const role = uri.pathname.slice(1)
    const resource = uri.searchParams.get("resource")
    const allowed = role === "web" ? ["api://directory", "https://database.windows.net/"] : ["https://database.windows.net/"]
    if (!["web", "directory"].includes(role) || uri.searchParams.get("client_id") !== role ||
        req.headers["x-identity-header"] !== process.env[role.toUpperCase() + "_HEADER"] || !allowed.includes(resource)) {
      res.writeHead(403).end()
      return
    }
    res.writeHead(200, {"Content-Type":"application/json"}).end(JSON.stringify({
      access_token: sign(role, resource), expires_on: Math.floor(Date.now()/1000)+300
    }))
  }).listen(8080)
} else if (process.env.FIXTURE_ROLE === "app") {
  // The SQL Server developer container uses SQL logins. Validate the requested Entra identity before adapting that connection.
  const sql = require("/app/node_modules/mssql")
  require("/app/server.cjs").serve(async config => {
    const role = process.env.APP_ROLE
    if (config.authentication.type !== "azure-active-directory-access-token" ||
        verified(config.authentication.options.token, "https://database.windows.net/") !== role ||
        !config.options.encrypt || config.options.trustServerCertificate) throw new Error("Unexpected SQL identity or TLS configuration")
    const {authentication, ...native} = config
    return new sql.ConnectionPool({...native, user: "fixture_" + role, password: process.env.SQL_TEST_PASSWORD,
      options: {...native.options, trustServerCertificate: true}}).connect()
  })
} else {
  const role = process.env.FIXTURE_ROLE
  https.createServer({key: fs.readFileSync("/tls/server.key"), cert: fs.readFileSync("/tls/server.crt")}, async (req,res) => {
    try {
      const subject = verified((req.headers.authorization || "").replace(/^Bearer /,""), role === "web-gate" ? "api://web" : "api://directory")
      if (role === "web-gate" ? (!subject && req.url !== "/health") : subject !== "web") {res.writeHead(401).end(); return}
      const headers = {"content-type":req.headers["content-type"] || "application/json"}
      if (role === "web-gate" && subject) headers["x-ms-client-principal-id"] = subject
      if (req.headers["idempotency-key"]) headers["idempotency-key"] = req.headers["idempotency-key"]
      const body = []
      for await (const chunk of req) body.push(chunk)
      const response = await fetch(process.env.UPSTREAM+req.url, {method:req.method, headers,
        ...(body.length ? {body:Buffer.concat(body)} : {}), signal:AbortSignal.timeout(12000)})
      res.writeHead(response.status, {"Content-Type":"application/json"}).end(await response.text())
    } catch {res.writeHead(503).end()}
  }).listen(8443)
}
