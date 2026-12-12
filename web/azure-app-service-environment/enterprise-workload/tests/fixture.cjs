// Local service-boundary adapters. The workload containers run the same app.cjs as App Service.
const crypto = require("node:crypto")
const fs = require("node:fs")
const http = require("node:http")
const https = require("node:https")
const {ROLE, PORT = "8443", UPSTREAM, SIGNING_KEY} = process.env
const id = {web: "web-user-identity", api: "api-user-identity"}
const aud = {web: "api://web-registration", api: "api://api-registration", data: "https://cosmos.azure.com"}
let nextWorker = 0
const body = text => Buffer.from(text).toString("base64url")
function sign(subject, audience) {
  const payload = body(JSON.stringify({sub: subject, aud: audience, exp: Math.floor(Date.now() / 1000) + 300}))
  const signature = crypto.createHmac("sha256", SIGNING_KEY).update(payload).digest("base64url")
  return payload + "." + signature
}
function check(token, subject, audience) {
  try {
    const [payload, signature] = token.split(".")
    const compare = crypto.createHmac("sha256", SIGNING_KEY).update(payload).digest("base64url")
    const c = JSON.parse(Buffer.from(payload, "base64url"))
    return signature === compare && c.sub === subject && c.aud === audience && c.exp > Date.now() / 1000
  } catch { return false }
}
async function cosmos(method, path, kind, resource, data) {
  const date = new Date().toUTCString()
  const key = Buffer.from(fs.readFileSync("/fixture/emulator.key", "utf8").trim(), "base64")
  const sig = crypto.createHmac("sha256", key).update([method.toLowerCase(), kind, resource, date.toLowerCase(), "", ""].join("\n")).digest("base64")
  const headers = {"x-ms-date": date, "x-ms-version": "2018-12-31", "content-type": "application/json",
    authorization: encodeURIComponent("type=master&ver=1.0&sig=" + sig)}
  if (kind === "docs") headers["x-ms-documentdb-partitionkey"] = '["catalog"]'
  return fetch("http://db:8081/" + path, {method, headers, body: data ? JSON.stringify(data) : undefined, signal: AbortSignal.timeout(3000)})
}
async function seed() {
  for (const [path, kind, parent, data] of [
    ["dbs", "dbs", "", {id: "catalog"}],
    ["dbs/catalog/colls", "colls", "dbs/catalog", {id: "items", partitionKey: {paths: ["/partition"], kind: "Hash", version: 2}}],
    ["dbs/catalog/colls/items/docs", "docs", "dbs/catalog/colls/items", {id: "featured", partition: "catalog", title: "Private Cosmos fixture"}]
  ]) {
    const r = await cosmos("POST", path, kind, parent, data)
    if (![201, 409].includes(r.status)) throw Error("Fixture seed returned " + r.status + ": " + await r.text())
  }
}
async function handler(req, res) {
  const url = new URL(req.url, "http://fixture")
  const send = (status, data) => { res.writeHead(status, {"content-type": "application/json"}); res.end(data) }
  const copy = async result => send(result.status, await result.text())
  try {
    if (ROLE === "identity") {
      const role = url.pathname.slice(1)
      const cache = role === "web" && process.env.REDIS_TOKEN && url.searchParams.get("resource") === "https://redis.azure.com/"
      const target = cache ? "https://redis.azure.com/" : (role === "web" ? aud.api : aud.data)
      if (!id[role] || req.headers["x-identity-header"] !== process.env[role.toUpperCase() + "_HEADER"] ||
          url.searchParams.get("client_id") !== id[role] || url.searchParams.get("resource") !== target ||
          url.searchParams.get("api-version") !== "2019-08-01") return send(403, "{}")
      return send(200, JSON.stringify({access_token: cache ? process.env.REDIS_TOKEN : sign(id[role], target), expires_on: Math.floor(Date.now() / 1000) + 300}))
    }
    if (ROLE === "data") {
      const auth = decodeURIComponent(req.headers.authorization || "")
      const prefix = "type=aad&ver=1.0&sig="
      if (!auth.startsWith(prefix) || !check(auth.slice(prefix.length), id.api, aud.data)) return send(403, "{}")
      const path = url.pathname.slice(1)
      const item = path === "dbs/catalog/colls/items/docs/featured"
      if (req.method !== "GET" || (!item && path !== "dbs/catalog/colls/items")) return send(403, "{}")
      if (item && req.headers["x-ms-documentdb-partitionkey"] !== '["catalog"]') return send(400, "{}")
      return copy(await cosmos("GET", path, item ? "docs" : "colls", path))
    }
    // Each Azure App Service frontend enforces Easy Auth before proxying into the application process.
    if (ROLE === "web" || ROLE === "api") {
      const health = ROLE === "web" && url.pathname === "/health"
      const token = (req.headers.authorization || "").replace(/^Bearer /, "")
      if (!health && !check(token, ROLE === "web" ? "member" : id.web, aud[ROLE])) return send(401, "{}")
      if (ROLE === "web" && process.env.WEB_WORKERS) {
        const workers = process.env.WEB_WORKERS.split(",")
        const first = nextWorker++ % workers.length
        for (let i = 0; i < workers.length; i++) {
          const worker = workers[(first + i) % workers.length]
          try {
            const result = await fetch(worker + url.pathname, {signal: AbortSignal.timeout(10000)})
            if (result.status < 500) {
              console.log("Served by " + new URL(worker).hostname)
              return copy(result)
            }
          } catch { /* Try the other local worker. */ }
        }
        return send(503, "{}")
      }
      return copy(await fetch(UPSTREAM + url.pathname, {signal: AbortSignal.timeout(10000)}))
    }
    if (ROLE === "edge") {
      if (req.headers.host?.split(":")[0] !== "catalog.example.test" || url.pathname !== "/catalog") return send(404, "{}")
      if (!(await fetch(UPSTREAM + "/health", {signal: AbortSignal.timeout(10000)})).ok) return send(502, "{}")
      return copy(await fetch(UPSTREAM + url.pathname, {headers: {authorization: req.headers.authorization || ""}, signal: AbortSignal.timeout(10000)}))
    }
    send(404, "{}")
  } catch { send(ROLE === "edge" ? 502 : 503, "{}") }
}
if (process.argv[2] === "seed") {
  seed().catch(error => {console.error(error.message); process.exitCode = 1})
} else if (process.argv[2] === "token") {
  process.stdout.write(sign(process.argv[3], process.argv[4]))
} else if (ROLE === "identity") {
  http.createServer(handler).listen(8080)
} else {
  https.createServer({key: fs.readFileSync("/fixture/tls.key"), cert: fs.readFileSync("/fixture/tls.crt")}, handler).listen(Number(PORT))
}
