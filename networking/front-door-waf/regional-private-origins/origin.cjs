const http = require("node:http")

const role = process.env.ORIGIN_ROLE
const region = process.env.DEPLOYMENT_REGION
if (!role || !region) throw new Error("Set ORIGIN_ROLE and DEPLOYMENT_REGION.")

const server = http.createServer((req, res) => {
  const path = new URL(req.url, "http://origin").pathname
  if (!["GET", "HEAD"].includes(req.method)) {
    res.writeHead(405, {Allow: "GET, HEAD"})
    return res.end()
  }
  const healthy = process.env.ORIGIN_READY !== "false"
  const status = path === "/health" ? (healthy ? 200 : 503) : (path === "/" ? 200 : 404)
  const body = JSON.stringify({role, region, healthy})
  res.writeHead(status, {
    "Content-Type": "application/json",
    "Content-Length": Buffer.byteLength(body),
    "Cache-Control": "no-store",
  })
  res.end(req.method === "HEAD" ? undefined : body)
})
server.listen(Number(process.env.PORT || 8080), process.env.BIND_HOST || "0.0.0.0", () => {
  console.log(`Serving ${role} in ${region} on ${server.address().port}`)
})
