// Thin client for the Check Runner API (same origin in production, proxied by Vite in dev).
const KEY = (() => { try { return localStorage.getItem('gl_api_key') || '' } catch { return '' } })()
const headers = () => ({ 'Content-Type': 'application/json', ...(KEY ? { 'x-api-key': KEY } : {}) })

async function req(method, path, body) {
  const r = await fetch(path, { method, headers: headers(), body: body ? JSON.stringify(body) : undefined })
  const data = await r.json().catch(() => ({}))
  if (!r.ok) throw new Error(data.error || (typeof data.detail === 'string' ? data.detail : JSON.stringify(data.detail)) || `HTTP ${r.status}`)
  return data
}

export const api = {
  meta: () => req('GET', '/api/meta'),
  periods: (ledgerId) => req('GET', `/api/periods/${ledgerId}`),
  checks: () => req('GET', '/api/checks'),
  startRun: (body) => req('POST', '/api/runs', body),
  runs: (limit = 50) => req('GET', `/api/runs?limit=${limit}`),
  run: (id) => req('GET', `/api/runs/${id}`),
  log: (id) => req('GET', `/api/runs/${id}/log`),
  progress: (id) => req('GET', `/api/runs/${id}/progress`),
  exception: (id) => req('GET', `/api/exceptions/${id}`),
  exceptions: (f) => req('GET', `/api/exceptions?${qs(f)}`),
  exceptionFilters: () => req('GET', '/api/exceptions/filters'),
  clearCache: () => req('POST', '/api/cache/clear'),
}

// ?a=1&b=2 without the empty values
export const qs = (f) => Object.entries(f || {}).filter(([, v]) => v !== '' && v !== null && v !== undefined)
  .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(v)}`).join('&')

// Excel downloads (fetch, so the x-api-key header goes with it). The server names the file.
export const xlsxUrl = {
  run: (runId) => `/api/runs/${runId}/export.xlsx`,
  list: (f) => `/api/exceptions/export.xlsx?${qs(f)}`,
}
export async function download(path, fallbackName = 'GL_audit_exceptions.xlsx') {
  const r = await fetch(path, { headers: headers() })
  if (!r.ok) {
    const d = await r.json().catch(() => ({}))
    throw new Error(d.error || (typeof d.detail === 'string' ? d.detail : '') || `HTTP ${r.status}`)
  }
  const blob = await r.blob()
  const m = /filename="?([^";]+)"?/i.exec(r.headers.get('content-disposition') || '')
  const a = document.createElement('a')
  a.href = URL.createObjectURL(blob)
  a.download = m ? m[1] : fallbackName
  document.body.appendChild(a); a.click(); a.remove()
  setTimeout(() => URL.revokeObjectURL(a.href), 4000)
}

// Server-Sent Events over fetch (works with the x-api-key header).
export async function streamSSE(path, onEvent, signal) {
  const r = await fetch(path, { headers: headers(), signal })
  if (!r.ok || !r.body) throw new Error(`HTTP ${r.status}`)
  const reader = r.body.getReader()
  const dec = new TextDecoder()
  let buf = ''
  for (;;) {
    const { value, done } = await reader.read()
    if (done) break
    buf += dec.decode(value, { stream: true })
    let i
    while ((i = buf.indexOf('\n\n')) >= 0) {
      const chunk = buf.slice(0, i); buf = buf.slice(i + 2)
      const line = chunk.split('\n').find((l) => l.startsWith('data: '))
      if (line) { try { onEvent(JSON.parse(line.slice(6))) } catch { /* ignore */ } }
    }
  }
}

export const money = (v) => (v === null || v === undefined || v === '' ? '' :
  Number(v).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 }))
// "3 min 12 s" from seconds
export const fmtSecs = (sec) => {
  if (sec === null || sec === undefined || isNaN(sec)) return ''
  if (sec < 1) return `${Math.round(Math.max(0, sec) * 1000)} ms`
  if (sec < 10) return `${sec.toFixed(1)} s`
  const s = Math.round(sec)
  if (s < 60) return `${s} s`
  const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), r = s % 60
  return h ? `${h} h ${m} min ${r} s` : `${m} min ${r} s`
}
// seconds between two "YYYY-MM-DD HH:MM:SS" values (both from the database clock)
export const secsBetween = (a, b) => {
  if (!a || !b) return null
  const p = (x) => new Date(String(x).replace(' ', 'T')).getTime()
  const d = (p(b) - p(a)) / 1000
  return isNaN(d) ? null : d
}
export const hhmm = (d) => (d ? String(d).slice(0, 16).replace('T', ' ') : '')
export const stateTag = (s) => <span className={`tag ${String(s || '').toLowerCase()}`}>{s}</span>
