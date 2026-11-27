import React, { useEffect, useState } from 'react'
import { api, hhmm, fmtSecs, secsBetween, xlsxUrl } from '../api.jsx'
import DownloadButton from './DownloadButton.jsx'

// The last runs, shown under "Run now". Refreshes when a run ends (refreshKey) and while one is running.
export default function RecentRuns({ refreshKey, ledgerNames = {}, onOpenRun, onOpenExceptions, limit = 8 }) {
  const [runs, setRuns] = useState(null)
  const [err, setErr] = useState('')
  const load = () => api.runs(limit).then((r) => { setRuns(r.runs); setErr('') }).catch((e) => setErr(e.message))
  useEffect(() => { load() }, [refreshKey])
  useEffect(() => {
    if (!(runs || []).some((r) => r.status === 'RUNNING')) return
    const t = setTimeout(load, 4000)
    return () => clearTimeout(t)
  }, [runs])

  return (
    <div className="card recent" style={{ marginTop: 24 }}>
      <div className="tile-h"><b>Recent runs</b><span className="muted small">last {limit} · click a run to open it</span></div>
      {err && <div className="err">{err}</div>}
      {!runs ? <p className="muted small">Loading…</p> : !runs.length ? <p className="muted small">No runs yet.</p> : (
        <table className="t">
          <thead><tr><th>Run</th><th>Ledger</th><th>Period</th><th>Started</th><th>By</th><th className="num">Duration</th>
            <th>Status</th><th className="num">Exceptions</th><th></th></tr></thead>
          <tbody>{runs.map((r) => {
            const done = r.status === 'COMPLETE' || r.status === 'PARTIAL'
            return (
              <tr key={r.run_id} className="click" onClick={() => onOpenRun(r.run_id)}>
                <td><b>R-{r.run_id}</b></td>
                <td>{ledgerNames[r.ledger_id] || r.ledger_id}</td>
                <td>{r.period_name}</td>
                <td className="nowrap">{hhmm(r.started_at)}</td>
                <td>{r.started_by}</td>
                <td className="num nowrap">{r.ended_at ? fmtSecs(secsBetween(r.started_at, r.ended_at)) : 'running…'}</td>
                <td><span className={`status ${String(r.status).toLowerCase()}`}>{r.status}</span></td>
                <td className="num">{r.exceptions_found ?? ''}</td>
                <td className="row-actions" onClick={(e) => e.stopPropagation()}>
                  {done && <>
                    <button className="btn ghost sm" onClick={() => onOpenExceptions({ ledger: r.ledger_id, period: r.period_name, run: r.run_id })}>
                      Exceptions</button>
                    <DownloadButton url={xlsxUrl.run(r.run_id)} label="Excel" />
                  </>}
                </td>
              </tr>)
          })}</tbody>
        </table>)}
    </div>
  )
}
