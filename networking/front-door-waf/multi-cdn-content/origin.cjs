const http = require("node:http")
const {createHash} = require("node:crypto")

const releases = ["first", "second"].map(message => {
  const body = Buffer.from(`export const message = ${JSON.stringify(message)};\n`)
  const digest = createHash("sha256").update(body).digest("hex")
  return {path: `/assets/${digest}.js`, digest, body}
})
const revision = process.env.RELEASE || "v1"
const current = {v1: releases[0], v2: releases[1]}[revision]
const region = process.env.DEPLOYMENT_REGION
if (!region || !current) throw new Error("Set DEPLOYMENT_REGION and select RELEASE v1 or v2.")

const server = http.createServer((req, res) => {
  const path = new URL(req.url, "http://assets").pathname
  const send = (status, type, body, extra = {}) => {
    res.writeHead(status, {"Content-Type": type, "Content-Length": Buffer.byteLength(body),
      "Cache-Control": "no-store", "X-Origin-Region": region, ...extra})
    res.end(req.method === "HEAD" ? undefined : body)
  }
  if (!["GET", "HEAD"].includes(req.method)) return send(405, "text/plain", "", {Allow: "GET, HEAD"})
  if (process.env.ORIGIN_READY === "false") return send(503, "text/plain", "Unavailable")
  if (path === "/health") return send(200, "text/plain", "ready")
  if (path === "/manifest.json") {
    return send(200, "application/json", JSON.stringify({release: revision, asset: current.path, sha256: current.digest}))
  }
  const asset = releases.find(r => path === r.path)
  if (!asset) return send(404, "text/plain", "No such asset")
  const tag = `"${asset.digest}"`
  const cache = {"Cache-Control": "public, max-age=86400, s-maxage=86400, immutable", ETag: tag}
  if (req.headers["if-none-match"] === tag) {
    res.writeHead(304, cache)
    return res.end()
  }
  return send(200, "text/javascript", asset.body, cache)
})
server.listen(Number(process.env.PORT || 8080), process.env.BIND_HOST || "0.0.0.0", () => {
  console.log(`Serving ${region} ${revision} on ${server.address().port}`)
})
