const tls = require("node:tls")

// This workload uses AUTH, GET and SETEX over RESP2. Each short-lived connection authenticates with a current Entra token.
function command(parts) {
  const fields = parts.map(part => {
    const value = String(part)
    return "$" + Buffer.byteLength(value) + "\r\n" + value + "\r\n"
  })
  return "*" + fields.length + "\r\n" + fields.join("")
}

function reply(buffer, start) {
  const end = buffer.indexOf("\r\n", start)
  if (end < 0) return
  const type = String.fromCharCode(buffer[start])
  const header = buffer.toString("utf8", start + 1, end)
  if (type === "+") return {value: header, end: end + 2}
  if (type !== "$" || !/^-?\d+$/.test(header)) throw new Error("Cache command failed")
  const size = Number(header)
  if (size === -1) return {value: null, end: end + 2}
  if (size < 0 || size > 16384) throw new Error("Invalid cache response size")
  const data = end + 2
  if (buffer.length < data + size + 2) return
  if (buffer.toString("ascii", data + size, data + size + 2) !== "\r\n") throw new Error("Invalid cache response")
  return {value: buffer.toString("utf8", data, data + size), end: data + size + 2}
}

function execute(token, args) {
  return new Promise((resolve, reject) => {
    const host = process.env.REDIS_HOST
    const socket = tls.connect({host, port: Number(process.env.REDIS_PORT || 10000), servername: host, minVersion: "TLSv1.2"})
    const timer = setTimeout(() => socket.destroy(new Error("Cache operation timed out")), 2000)
    let data = Buffer.alloc(0)
    let complete = false
    socket.once("secureConnect", () => socket.write(command(["AUTH", process.env.IDENTITY_PRINCIPAL_ID, token]) + command(args)))
    socket.on("data", chunk => {
      try {
        data = Buffer.concat([data, chunk])
        if (data.length > 16512) throw new Error("Cache response exceeded limit")
        const auth = reply(data, 0)
        if (!auth) return
        if (auth.value !== "OK") throw new Error("Cache authentication failed")
        const result = reply(data, auth.end)
        if (!result) return
        complete = true
        resolve(result.value)
        socket.destroy()
      } catch (error) { socket.destroy(error) }
    })
    socket.once("error", reject)
    socket.once("close", () => {
      clearTimeout(timer)
      if (!complete) reject(new Error("Cache connection closed"))
    })
  })
}

const key = "enterprise-catalog:featured"
exports.read = async token => {
  const raw = await execute(token, ["GET", key])
  if (raw === null) return null
  const value = JSON.parse(raw)
  if (value?.featured?.id !== "featured" || typeof value.featured.title !== "string") return null
  return value
}
exports.write = async (token, value) => {
  const data = JSON.stringify(value)
  if (value?.featured && Buffer.byteLength(data) <= 16384) await execute(token, ["SETEX", key, 30, data])
}
