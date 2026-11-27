import React, { useEffect, useState } from 'react'
import { api, fmtSecs, xlsxUrl } from '../api.jsx'
import ProcessFlow from '../components/ProcessFlow.jsx'
import RecentRuns from '../components/RecentRuns.jsx'
import DownloadButton from '../components/DownloadButton.jsx'

const RUNNING = ['RUNNING', 'STARTING']
const sleep = (ms) => new Promise((r) => setTimeout(r, ms))

export default function RunNow({ meta, onDone, onOpenRun, onOpenExceptions }) {
  const [ledger, setLedger] = useState('')
  const [periods, setPeriods] = useState([])
  const [period, setPeriod] = useState('')
  const [user, setUser] = useState(() => { try { return localStorage.getItem('gl_user') || '' } catch { return '' } })
  const [scope, setScope] = useState('ALL')
  const [checks, setChecks] = useState([])
  const [picked, setPicked] = useState([])
  const [busy, setBusy] = useState(false)
  const [err, setErr] = useState('')
  const [run, setRun] = useState(null)          // { run_id, status }
  const [prog, setProg] = useState(null)        // GET /api/runs/{id}/progress
  const [got, setGot] = useState(0)             // when prog was fetched (browser clock)
  const [now, setNow] = useState(Date.now())
  const [recentKey, setRecentKey] = useState(0) // bump -> Recent runs reloads
  useEffect(() => {                             // smooth timer between two progress polls
    if (!run || !RUNNING.includes(prog?.status || 'RUNNING')) return
    const id = setInterval(() => setNow(Date.now()), 250)
    return () => clearInterval(id)
  }, [run, prog?.status])

  useEffect(() => {
    if (!meta) return
    if (!ledger && meta.ledgers.length) setLedger(String(meta.ledgers[0].ledger_id))
    if (!user) setUser(meta.default_user || '')
  }, [meta])
  useEffect(() => {
    if (!ledger) return
    api.periods(ledger).then((p) => { setPeriods(p.periods); setPeriod((x) => x || p.default_period || '') }).catch((e) => setErr(e.message))
  }, [ledger])
  useEffect(() => { api.checks().then((c) => setChecks(c.checks.filter((x) => x.status === 'ACTIVE'))).catch(() => {}) }, [])

  const start = async () => {
    setBusy(true); setErr(''); setRun(null); setProg(null)
    try { localStorage.setItem('gl_user', user) } catch { /* ignore */ }
    try {
      const { run_id } = await api.startRun({ ledger_id: Number(ledger), period_name: period, trigger_type: 'RUN_NOW',
        started_by: user||"SIYA", check_codes: scope === 'PICK' ? picked : null })
      setRun({ run_id, ledger: Number(ledger), period })
      setRecentKey((k) => k + 1)
      for (;;) {                                  // poll the live progress until the run ends
        let p = null
        try { p = await api.progress(run_id) } catch { /* not there yet */ }
        if (p) { setProg(p); setGot(Date.now()); setNow(Date.now()) }
        if (p && !RUNNING.includes(p.status)) { setRun({ run_id, ledger: Number(ledger), period, status: p.status }); break }
        await sleep(700)
      }
      onDone && onDone()
      setRecentKey((k) => k + 1)
    } catch (e) { setErr(e.message) }
    setBusy(false)
  }

  const live = run && !run.status
  const elapsed = prog ? (prog.elapsed || 0) + (live ? Math.max(0, (now - got) / 1000) : 0) : 0
  const total = prog?.stages?.save?.exceptions ?? prog?.exceptions_found ?? prog?.stages?.checks?.exceptions

  return (
    <>
      <h1 className="page">Run now</h1>
      <p className="lead">Run the active GL audit checks for one ledger and period. Each exception is explained by the AI,
        and every number in the answer is verified against the evidence.</p>
      <div className="grid-run">
        <div className="card">
          {err && <div className="err">{err}</div>}
          <div className="field"><label>Ledger</label>
            <select className="select" value={ledger} onChange={(e) => { setLedger(e.target.value); setPeriod('') }}>
              {(meta?.ledgers || []).map((l) => <option key={l.ledger_id} value={l.ledger_id}>{l.name} ({l.ledger_id} · {l.currency_code})</option>)}
            </select></div>
          <div className="row2">
            <div className="field"><label>Period</label>
              <select className="select" value={period} onChange={(e) => setPeriod(e.target.value)}>
                {periods.map((p) => <option key={p.period_name} value={p.period_name}>{p.period_name}{p.status === 'O' ? ' (open)' : p.status === 'C' ? ' (closed)' : ''}</option>)}
              </select></div>
            <div className="field"><label>Started by</label>
              <input className="input" value={user} onChange={(e) => setUser(e.target.value.toUpperCase())} /></div>
          </div>
          <div className="choice">
            <button className={scope === 'ALL' ? 'on' : ''} onClick={() => setScope('ALL')}>All active checks ({checks.length})</button>
            <button className={scope === 'PICK' ? 'on' : ''} onClick={() => setScope('PICK')}>Only the checks I pick{scope === 'PICK' ? ` (${picked.length})` : ''}</button>
          </div>
          {scope === 'PICK' && (
            <div className="check-grid" style={{ marginBottom: 16 }}>
              {checks.map((c) => (
                <label key={c.check_code} title={c.name}>
                  <input type="checkbox" checked={picked.includes(c.check_code)}
                    onChange={(e) => setPicked((p) => e.target.checked ? [...p, c.check_code] : p.filter((x) => x !== c.check_code))} />
                  <b>{c.check_code}</b> <span className="muted small">{c.type_code}</span>
                </label>))}
            </div>)}
          <button className="btn primary" disabled={busy || !ledger || !period || (scope === 'PICK' && !picked.length)} onClick={start}>
            {busy ? 'Running…' : 'Start run'}</button>
        </div>
        <div className="card pf-card-wrap">
          <div className="pf-top">
            <div>
              <div className="pf-run">{run ? `Run ${run.run_id}` : 'Progress'}</div>
              <div className="muted small">{run ? `${meta?.ledgers?.find((l) => String(l.ledger_id) === ledger)?.name || ledger} · ${period}` : 'Pick a ledger and period, then start a run.'}</div>
            </div>
            {run && <div className="pf-clock">
              <span className={live ? 'pf-live' : ''}>{live ? 'Running' : 'Total'}</span>
              <b>{fmtSecs(elapsed) || '0 ms'}</b>
              {run.status && <span className={`status ${run.status.toLowerCase()}`}>{run.status}</span>}
            </div>}
          </div>

          {!run && <div className="pf-empty">
            <div className="pf-empty-dot" />
            <p>The steps appear here as the run goes: finding the exceptions, gathering evidence, working out
              signals, the AI investigation and the check of every AI answer.</p></div>}
          {run && <ProcessFlow progress={prog} />}

          {run?.status && <div className="pf-done">
            <div>
              <b>{run.status === 'FAILED' ? 'The run failed' : `${total ?? 0} exception${total === 1 ? '' : 's'} found`}</b>
              <span className="muted"> · finished in {fmtSecs(elapsed)}</span>
              {prog?.error_text && <div className="pf-warn" style={{ marginTop: 8 }}>{prog.error_text}</div>}
            </div>
            {run.status !== 'FAILED' && <div className="pf-done-actions">
              {total > 0 && <button className="btn dark" onClick={() => onOpenExceptions({ ledger: run.ledger, period: run.period, run: run.run_id })}>
                See the exceptions</button>}
              {total > 0 && <DownloadButton url={xlsxUrl.run(run.run_id)} className="btn ghost" />}
              <button className="btn ghost" onClick={() => onOpenRun(run.run_id)}>Open the run</button>
            </div>}
          </div>}
        </div>
      </div>
      <RecentRuns refreshKey={recentKey} onOpenRun={onOpenRun} onOpenExceptions={onOpenExceptions}
        ledgerNames={Object.fromEntries((meta?.ledgers || []).map((l) => [l.ledger_id, l.name]))} />
    </>
  )
}
