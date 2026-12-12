const http = require("node:http")

const role = process.env.APP_ROLE
const port = Number(process.env.PORT || 8080)
if (!["web", "api"].includes(role)) throw new Error("APP_ROLE must be web or api")
const apiResource = process.env.API_RESOURCE
const cosmosResource = "https://cosmos.azure.com"
const cache = role === "web" && process.env.REDIS_HOST ? require("./cache.cjs") : null
const tokens = new Map()

async function token(resource) {
  const cachedToken = tokens.get(resource)
  if (cachedToken && Date.now() < cachedToken.expires - 120000) return cachedToken.value
  const endpoint = new URL(process.env.IDENTITY_ENDPOINT)
  endpoint.searchParams.set("api-version", "2019-08-01")
  endpoint.searchParams.set("resource", resource)
  endpoint.searchParams.set("client_id", process.env.IDENTITY_CLIENT_ID)
  const response = await fetch(endpoint, {headers: {"X-IDENTITY-HEADER": process.env.IDENTITY_HEADER}, signal: AbortSignal.timeout(5000)})
  if (!response.ok) throw new Error("Identity unavailable")
  const result = await response.json()
  if (!result.access_token) throw new Error("Identity returned no access token")
  tokens.set(resource, {value: result.access_token, expires: 1000 * Number(result.expires_on)})
  return result.access_token
}

async function readCatalog() {
  if (role === "web") {
    let cacheToken
    if (cache) {
      try {
        cacheToken = await token("https://redis.azure.com/")
        const hit = await cache.read(cacheToken)
        if (hit) return hit
      } catch {
        cacheToken = undefined
      }
    }
    const auth = await token(apiResource)
    const response = await fetch(new URL("/catalog", process.env.API_URL), {
      headers: {Authorization: "Bearer " + auth}, redirect: "error", signal: AbortSignal.timeout(8500)
    })
    if (!response.ok) throw new Error("Private API unavailable")
    const catalog = await response.json()
    if (cacheToken) {
      try { await cache.write(cacheToken, catalog) } catch { /* Retain the successful origin response. */ }
    }
    return catalog
  }
  const endpoint = new URL("/dbs/catalog/colls/items/docs/featured", process.env.COSMOS_URL)
  const auth = await token(cosmosResource)
  const response = await fetch(endpoint, {
    headers: {
      authorization: encodeURIComponent("type=aad&ver=1.0&sig=" + auth),
      "x-ms-date": new Date().toUTCString(), "x-ms-version": "2018-12-31",
      "x-ms-documentdb-partitionkey": JSON.stringify(["catalog"])
    }, redirect: "error", signal: AbortSignal.timeout(5000)
  })
  if (response.status === 404) {
    const container = await fetch(new URL("/dbs/catalog/colls/items", endpoint), {
      headers: {authorization: encodeURIComponent("type=aad&ver=1.0&sig=" + auth),
        "x-ms-date": new Date().toUTCString(), "x-ms-version": "2018-12-31"},
      redirect: "error", signal: AbortSignal.timeout(5000)
    })
    if (!container.ok) throw new Error("Private container unavailable")
    return {featured: null}
  }
  if (!response.ok) throw new Error("Private data service unavailable")
  const doc = await response.json()
  return {featured: {id: doc.id, title: doc.title}}
}

http.createServer(async (req, res) => {
  const path = new URL(req.url, "http://localhost").pathname
  const reply = (status, body) => {
    res.writeHead(status, {"Content-Type": "application/json", "Cache-Control": "no-store"})
    res.end(JSON.stringify(body))
  }
  if (req.method !== "GET") return reply(405, {error: "Method unavailable"})
  if (!["/catalog", "/health"].includes(path)) return reply(404, {error: "Unknown path"})
  try {
    const catalog = await readCatalog()
    reply(200, path === "/health" ? {ready: true} : catalog)
  } catch {
    reply(503, {error: "Dependency unavailable"})
  }
}).listen(port, () => console.log("Serving " + role + " on port " + port))
