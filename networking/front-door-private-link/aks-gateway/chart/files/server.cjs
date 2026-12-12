const fs = require("node:fs")
const https = require("node:https")
const server = https.createServer({
  cert: fs.readFileSync("/tls/tls.crt"), key: fs.readFileSync("/tls/tls.key"), minVersion: "TLSv1.2"
}, (req, res) => {
  const path = new URL(req.url, "https://localhost").pathname
  const status = ["HEAD", "GET"].includes(req.method) ? (["/catalog", "/health"].includes(path) ? 200 : 404) : 405
  const payload = JSON.stringify(path === "/health" ? {ready: true} : {service: "aks-catalog"})
  res.writeHead(status, {"Content-Type": "application/json", "Content-Length": Buffer.byteLength(payload), "Cache-Control": "no-store"})
  res.end(req.method === "HEAD" ? undefined : payload)
})
server.listen(8443)
