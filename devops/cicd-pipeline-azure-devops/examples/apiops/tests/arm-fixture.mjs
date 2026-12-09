/* Preloaded only by local tests. Replace credential and HTTP boundaries of the actual CLI. */
import { DefaultAzureCredential } from '@azure/identity'
import { readFileSync, appendFileSync } from 'node:fs'

DefaultAzureCredential.prototype.getToken = async () => ({ token: 'offline', expiresOnTimestamp: Date.now() + 3600000 })
const fixture = new URL('../artifacts/apis/release-check/', import.meta.url)
const metadata = JSON.parse(readFileSync(new URL('apiInformation.json', fixture)))
const spec = readFileSync(new URL('specification.yaml', fixture), 'utf8')
const policy = readFileSync(new URL('policy.xml', fixture), 'utf8')
const reply = (value, status = 200) => Response.json(value, { status })
globalThis.fetch = async (input, init = {}) => {
  const url = new URL(input)
  const method = init.method || 'GET'
  if (url.href === 'https://fixture.blob.core.windows.net/api/spec') return new Response(spec)
  if (url.host !== 'management.azure.com') throw new Error('Unexpected outgoing request: ' + url.host)
  if (method === 'GET' && url.pathname.endsWith('/resourceGroups/rg-test')) return reply({ id: url.pathname })
  const [, service, path = ''] = url.pathname.match(/\/service\/([^/]+)\/?(.*)$/i) || []
  if (!service) throw new Error('Unexpected ARM route ' + url.pathname)
  const resource = { ...metadata, id: url.pathname.split('/apis')[0] + '/apis/release-check', name: 'release-check', type: 'Microsoft.ApiManagement/service/apis' }
  const body = init.body ? JSON.parse(init.body) : null
  appendFileSync(process.env.APIM_TRACE, JSON.stringify({ service, method, path, body }) + '\n')
  if (method !== 'GET') {
    if (service === 'source' || !['PUT', 'PATCH'].includes(method)) throw new Error('Invalid write')
    return reply({ ...body, name: 'release-check', id: url.pathname })
  }
  if (!path) return reply({ id: url.pathname, name: service, properties: {} })
  if (service !== 'source') return reply({ error: { code: 'ResourceNotFound' } }, 404)
  if (path === 'apis') return reply({ value: [resource, { ...resource, name: 'not-selected', id: resource.id.replace('release-check', 'not-selected') }] })
  if (url.searchParams.has('export')) return reply({ link: 'https://fixture.blob.core.windows.net/api/spec' })
  if (path === 'apis/release-check/revisions') return reply({ value: [{ apiId: resource.id, apiRevision: '1', isCurrent: true }] })
  if (path === 'apis/release-check') return reply(resource)
  const op = { id: resource.id + '/operations/get-status', name: 'get-status', properties: { method: 'GET', urlTemplate: '/status', displayName: 'Get status' } }
  if (path === 'apis/release-check/operations') return reply({ value: [op] })
  if (path === 'apis/release-check/operations/get-status') return reply(op)
  if (path === 'apis/release-check/policies/policy') return reply({ id: url.pathname, name: 'policy', properties: { format: 'rawxml', value: policy } })
  if (path.endsWith('/policy') || path.endsWith('/default') || path.endsWith('/wiki')) return reply({}, 404)
  return reply({ value: [] })
}
