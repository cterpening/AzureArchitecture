"use strict"
const http = require("node:http")
const sql = require("mssql")

const guid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
const fail = (status, message) => Object.assign(new Error(message), {httpStatus: status})
const tokens = new Map()

async function token(resource) {
  const current = tokens.get(resource)
  if (current && current.expires > Date.now() + 120000) return current.value
  const uri = new URL(process.env.IDENTITY_ENDPOINT)
  for (const [name, value] of Object.entries({"api-version": "2019-08-01", resource, client_id: process.env.IDENTITY_CLIENT_ID})) uri.searchParams.set(name, value)
  const response = await fetch(uri, {headers: {"X-IDENTITY-HEADER": process.env.IDENTITY_HEADER}, signal: AbortSignal.timeout(4000)})
  if (!response.ok) throw new Error("Managed identity unavailable")
  const result = await response.json()
  if (!result.access_token) throw new Error("Managed identity returned no access token")
  tokens.set(resource, {value: result.access_token, expires: Number(result.expires_on) * 1000})
  return result.access_token
}

async function payload(req) {
  if (req.headers["content-type"]?.split(";")[0] !== "application/json") throw fail(415, "Use application/json")
  let length = 0
  const chunks = []
  for await (const chunk of req) {
    length += chunk.length
    if (length > 2048) throw fail(413, "Expense body is too large")
    chunks.push(chunk)
  }
  let body
  try {body = JSON.parse(Buffer.concat(chunks).toString())} catch {throw fail(400, "Invalid JSON")}
  if (!body || typeof body !== "object" || Object.keys(body).sort().join(",") !== "amountCents,description" ||
      !Number.isInteger(body.amountCents) || body.amountCents < 1 || body.amountCents > 100000000 ||
      typeof body.description !== "string" || !body.description.trim() || body.description.trim().length > 200) {
    throw fail(400, "Supply integer amountCents and a description of 1–200 characters")
  }
  return {amountCents: body.amountCents, description: body.description.trim()}
}

function serve(connect = config => new sql.ConnectionPool(config).connect()) {
  const role = process.env.APP_ROLE
  if (!["web", "directory"].includes(role)) throw new Error("Choose the web or directory role")
  async function query(operation) {
    const pool = await connect({
      server: process.env.SQL_SERVER, database: process.env.SQL_DATABASE,
      authentication: {type: "azure-active-directory-access-token", options: {token: await token("https://database.windows.net/")}},
      options: {encrypt: true, trustServerCertificate: false},
      connectionTimeout: 6000, requestTimeout: 6000, pool: {min: 0, max: 2}
    })
    try {return await operation(pool.request())} finally {await pool.close()}
  }
  async function directory(path) {
    const response = await fetch(new URL(path, process.env.DIRECTORY_URL), {
      headers: {authorization: "Bearer " + await token(process.env.API_RESOURCE)}, redirect: "error", signal: AbortSignal.timeout(8500)
    })
    if (response.status === 404) throw fail(404, "No manager is configured for this employee")
    if (!response.ok) throw new Error("Directory unavailable")
    return response.json()
  }
  const server = http.createServer(async (req, res) => {
    const reply = (status, body) => {
      res.writeHead(status, {"Content-Type": "application/json", "Cache-Control": "no-store"})
      res.end(JSON.stringify(body))
    }
    try {
      const path = new URL(req.url, "http://localhost").pathname
      if (req.method === "GET" && path === "/health") {
        await query(request => request.query("SELECT 1 AS healthy"))
        if (role === "web") await directory("/health")
        return reply(200, {ready: true})
      }
      if (role === "directory") {
        const employee = path.match(/^\/manager\/([^/]+)$/)?.[1]
        if (req.method !== "GET" || !guid.test(employee || "")) return reply(404, {error: "Unknown directory route"})
        const result = await query(r => r.input("Employee", sql.UniqueIdentifier, employee).execute("expenses.LookupManager"))
        const manager = result.recordset[0]
        return manager ? reply(200, manager) : reply(404, {error: "Unknown employee"})
      }
      const employee = req.headers["x-ms-client-principal-id"]
      if (!guid.test(employee || "")) return reply(401, {error: "An authenticated employee identity is required"})
      if (req.method === "POST" && path === "/expenses") {
        const id = req.headers["idempotency-key"]
        if (!guid.test(id || "")) return reply(400, {error: "Use a UUID Idempotency-Key"})
        const {amountCents, description} = await payload(req)
        const manager = await directory("/manager/" + employee)
        const result = await query(r => r.input("Employee", sql.UniqueIdentifier, employee).input("ReportId", sql.UniqueIdentifier, id)
          .input("AmountCents", sql.Int, amountCents).input("Description", sql.NVarChar(200), description)
          .input("ManagerEmail", sql.NVarChar(254), manager.managerEmail).input("ManagerName", sql.NVarChar(100), manager.managerName)
          .execute("expenses.Submit"))
        const {created, ...report} = result.recordset[0]
        return reply(created ? 201 : 200, report)
      }
      const id = path.match(/^\/expenses\/([^/]+)$/)?.[1]
      if (req.method === "GET" && guid.test(id || "")) {
        const result = await query(r => r.input("Employee", sql.UniqueIdentifier, employee).input("ReportId", sql.UniqueIdentifier, id).execute("expenses.ReadReport"))
        return result.recordset.length ? reply(200, result.recordset[0]) : reply(404, {error: "Unknown report"})
      }
      reply(404, {error: "Unknown expense route"})
    } catch (error) {
      if (error.number === 51009) return reply(409, {error: "The idempotency key already belongs to a different submission"})
      if (error.number === 51010) return reply(409, {error: "The manager assignment changed; retry the submission"})
      reply(error.httpStatus || 503, {error: error.httpStatus ? error.message : "Dependency unavailable"})
    }
  })
  return server.listen(Number(process.env.PORT || 8080))
}

module.exports = {serve}
if (require.main === module) serve()
