const http = require("node:http")
http.createServer((req, res) => {
  const url = new URL(req.url, "http://backend")
  const scope = {"/external/status": "external", "/internal/status": "internal"}[url.pathname]
  const hasClientKey = req.headers["ocp-apim-subscription-key"] !== undefined || url.searchParams.has("subscription-key")
  const status = req.method !== "GET" ? 405 : hasClientKey ? 400 : scope ? 200 : 404
  res.writeHead(status, {"Content-Type": "application/json", "Cache-Control": "no-store"})
  res.end(JSON.stringify(status === 200 ? {service: "protected-api", scope} : {error: status}))
}).listen(Number(process.env.PORT || 8080), "0.0.0.0")
