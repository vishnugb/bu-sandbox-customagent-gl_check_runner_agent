import React, { useEffect, useMemo, useState } from 'react'
import { api, hhmm, money, stateTag, fmtSecs, secsBetween, xlsxUrl } from '../api.jsx'
import StepTimes from '../components/StepTimes.jsx'
import DownloadButton from '../components/DownloadButton.jsx'

export default function RunDetail({ runId, onOpen, onBack, onOpenExceptions }) {
  const [d, setD] = useState(null)
  const [tab, setTab] = useState('exceptions')
  const [log, setLog] = useState(null)
  const [err, setErr] = useState('')
  const [f, setF] = useState({ check: '', state: '', flag: '' })

  const load = () => api.run(runId).then(setD).catch((e) => setErr(e.message))
  useEffect(() => { setD(null); setLog(null); load() }, [runId])
  useEffect(() => { if (d?.active) { const t = setTimeout(load, 2000); return () => clearTimeout(t) } }, [d])
  useEffect(() => { if (tab === 'log' && !log) api.log(runId).then((x) => setLog(x.log)).catch((e) => setErr(e.message)) }, [tab])

  const rows = useMemo(() => (d?.exceptions || []).filter((e) =>
    (!f.check || e.check_code === f.check) && (!f.state || e.run_state === f.state) &&
    (!f.flag || (f.flag === 'needs' ? e.needs_investigation === 'Y' : f.flag === 'failed' ? e.claims_passed === 'N' : e.reused_from))), [d, f])

  if (err) return <div className="err">{err}</div>
  if (!d) return <p className="muted">Loading run {runId}…</p>
  const r = d.run, s = d.snapshot || {}, c = s.counts || {}
  return (
    <>
      <div className="x-head">
        <button className="btn ghost sm" onClick={onBack}>← Run now</button>
        {!d.active && r.status !== 'FAILED' && <div className="x-actions">
          <button className="btn dark sm" onClick={() => onOpenExceptions({ ledger: r.ledger_id, period: r.period_name, run: r.run_id })}>
            See the exceptions</button>
          <DownloadButton url={xlsxUrl.run(r.run_id)} />
        </div>}
      </div>
      <h1 className="page" style={{ marginTop: 12 }}>Run {r.run_id} · ledger {r.ledger_id} · {r.period_name}
        {' '}<span className={`status ${String(r.status).toLowerCase()}`}>{r.status}</span></h1>
      <p className="lead">{r.trigger_type} by {r.started_by} · {hhmm(r.started_at)} → {hhmm(r.ended_at) || '…'}
 · <b>total {fmtSecs(s.seconds ?? secsBetween(r.started_at, r.ended_at)) || 'running…'}</b>
        {s.check_ms && ` (check SQL time, summed: ${fmtSecs(Object.values(s.check_ms).reduce((a, b) => a + (b || 0), 0) / 1000)})`} · config {s.config_fingerprint}{s.config_from_cache ? ' (cached)' : ''}
        {(s.sql_statuses_allowed || []).includes('IN_TEST') && <> · <span className="tag partly">IN_TEST SQL allowed</span></>}</p>
      {r.error_text && <div className="err">{r.error_text}</div>}
      <div className="kpis">
        <div className="card kpi"><small>Exceptions</small><b>{r.exceptions_found ?? '…'}</b><span className="muted small">{c.new ?? 0} new · {c.open ?? 0} open · {c.cleared ?? 0} cleared</span></div>
        <div className="card kpi"><small>Investigated by AI</small><b>{c.investigated ?? '…'}</b><span className="muted small">{c.skipped_unchanged ?? 0} unchanged, answer reused</span></div>
        <div className="card kpi"><small>Need a person</small><b>{c.needs_investigation ?? '…'}</b><span className="muted small">claims passed {c.claims_passed ?? 0}</span></div>
        <div className="card kpi"><small>Queries / cache hits</small><b>{s.counters?.queries ?? '…'}</b><span className="muted small">{s.counters?.evidence_cache_hits ?? 0} evidence cache hits · {s.counters?.ai_calls ?? 0} AI calls</span></div>
      </div>
      <div className="tabs">
        {[['exceptions', `Exceptions (${d.exceptions.length})`], ['checks', `Checks (${d.checks.length})`], ['timing', 'Time taken'], ['log', 'Audit log'], ['params', 'Parameters']].map(([k, l]) =>
          <button key={k} className={tab === k ? 'on' : ''} onClick={() => setTab(k)}>{l}</button>)}
      </div>
      {tab === 'exceptions' && (
        <div className="card">
          <div className="filters">
            <select className="select" value={f.check} onChange={(e) => setF({ ...f, check: e.target.value })}>
              <option value="">All checks</option>{[...new Set(d.exceptions.map((e) => e.check_code))].map((c) => <option key={c}>{c}</option>)}</select>
            <select className="select" value={f.state} onChange={(e) => setF({ ...f, state: e.target.value })}>
              <option value="">NEW, OPEN and CLEARED</option><option>NEW</option><option>OPEN</option><option>CLEARED</option></select>
            <select className="select" value={f.flag} onChange={(e) => setF({ ...f, flag: e.target.value })}>
              <option value="">Any answer</option><option value="needs">Needs a person</option><option value="failed">Claims failed</option><option value="reused">Reused from last run</option></select>
            <span className="muted small">{rows.length} shown</span>
          </div>
          <table className="t">
            <thead><tr><th>ID</th><th>Check</th><th>Key</th><th className="num">Amount</th><th>State</th><th>Cause → fix</th><th>Claims</th><th>Explanation</th></tr></thead>
            <tbody>{rows.map((e) => (
              <tr key={e.exception_id} className="click" onClick={() => onOpen(e.exception_id)}>
                <td>{e.exception_id}</td>
                <td className="nowrap"><b>{e.check_code}</b><div className="muted small">{e.check_name}</div></td>
                <td className="mono nowrap">{e.exception_key}</td>
                <td className="num">{money(e.amount)}</td>
                <td>{stateTag(e.run_state)}{e.reused_from && <span className="tag reused" title={`copied from exception ${e.reused_from}`}>reused</span>}</td>
                <td className="small">{(e.causes || []).map((x) => x.cause_code).join(', ')}{e.fixes?.length ? ' → ' + e.fixes.map((x) => x.fix_code).join(', ') : ''}</td>
                <td>{e.run_state === 'CLEARED' ? '' : e.claims_passed === 'Y' ? <span className="tag ok">passed</span> : e.claims_passed === 'N' ? <span className="tag bad">failed</span> : <span className="tag wait">…</span>}
                  {e.needs_investigation === 'Y' && <span className="tag partly">needs a person</span>}</td>
                <td className="small"><div className="clamp2">{e.explanation || ''}</div></td>
              </tr>))}</tbody>
          </table>
        </div>)}
      {tab === 'checks' && (
        <div className="card">
          <table className="t">
            <thead><tr><th>Check</th><th>Type / variant</th><th>SQL revision</th><th>Evidence</th><th className="num">Exceptions</th><th className="num">Cleared</th><th className="num">ms</th><th>Problem</th></tr></thead>
            <tbody>{d.checks.map((c) => (
              <tr key={c.check_code}><td><b>{c.check_code}</b></td><td>{c.type_code} / {c.variant_key}</td>
                <td>{c.revision_no ?? '-'} <span className="muted small">{c.sql_status}</span></td>
                <td className="small">{(c.evidence || []).map((e) => `${e.code}${e.variant !== 'BASE' ? '/' + e.variant : ''}`).join(' · ')}</td>
                <td className="num">{c.exceptions}</td><td className="num">{c.cleared}</td><td className="num">{c.ms ?? ''}</td>
                <td className="small bad-t">{c.error || c.problem || ''}</td></tr>))}</tbody>
          </table>
          {Object.keys(s.skipped_checks || {}).length > 0 && <p className="muted small">Skipped: {Object.entries(s.skipped_checks).map(([k, v]) => `${k} (${v})`).join(', ')}</p>}
        </div>)}
      {tab === 'timing' && (
        <div className="card">
          {s.timings ? <StepTimes timings={s.timings} /> : <p className="muted">No step timings for this run (runs made before this version only have the total).</p>}
        </div>)}
      {tab === 'log' && (
        <div className="card">
          {!log ? <p className="muted">Loading…</p> : (
            <table className="t">
              <thead><tr><th>#</th><th>Time</th><th>Action</th><th>Object</th><th className="num">Rows</th><th>Detail</th></tr></thead>
              <tbody>{log.map((l) => (
                <tr key={l.log_id}><td>{l.log_id}</td><td className="nowrap">{hhmm(l.event_time)}</td>
                  <td><span className={`tag ${l.action === 'GUARD_REJECT' || l.action === 'CHECK_FAILED' ? 'bad' : l.action === 'AI_ANSWER' ? 'yes' : 'open'}`}>{l.action}</span></td>
                  <td className="mono">{l.object_type} {l.object_key}</td><td className="num">{l.row_count ?? ''}</td>
                  <td className="small">{['evidence', 'rule', 'ms', 'error', 'reason', 'claims_passed', 'causes', 'status', 'origin', 'label'].filter((k) => l.detail?.[k] != null)
                    .map((k) => `${k}: ${Array.isArray(l.detail[k]) ? l.detail[k].join(',') : l.detail[k]}`).join(' · ')}
                    {l.query_text && <details><summary className="muted">SQL</summary><pre className="sql">{l.query_text}</pre></details>}</td></tr>))}</tbody>
            </table>)}
        </div>)}
      {tab === 'params' && (
        <div className="card"><table className="t"><tbody>
          {Object.entries(d.parameters || {}).map(([k, v]) => <tr key={k}><td className="mono">{k}</td><td>{v}</td></tr>)}
          {Object.entries(s.period || {}).map(([k, v]) => <tr key={k}><td className="mono">:{k}</td><td>{v}</td></tr>)}
        </tbody></table></div>)}
    </>
  )
}
