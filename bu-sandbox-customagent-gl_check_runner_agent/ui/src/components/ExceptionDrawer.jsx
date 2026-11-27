import React, { useEffect, useState } from 'react'
import { api, hhmm, money, stateTag } from '../api.jsx'
import RowsTable from './RowsTable.jsx'

const sigTag = (v) => <span className={`tag ${String(v || '').toLowerCase()}`}>{v}</span>

export default function ExceptionDrawer({ id, onClose }) {
  const [d, setD] = useState(null)
  const [err, setErr] = useState('')
  const [ev, setEv] = useState(0)
  useEffect(() => { setD(null); api.exception(id).then((x) => { setD(x); setEv(0) }).catch((e) => setErr(e.message)) }, [id])

  const e = d?.exception
  const answers = d?.answers || []
  const last = answers[answers.length - 1]
  const cur = d?.evidence?.[ev]
  return (
    <>
      <div className="scrim" onClick={onClose} />
      <div className="drawer">
        <button className="btn ghost sm close" onClick={onClose}>Close</button>
        {err && <div className="err">{err}</div>}
        {!d ? <p className="muted">Loading…</p> : (
          <>
            <div className="muted small">Exception {e.exception_id} · run {e.run_id} · {e.check_code} {e.check_name} · {e.type_code}/{e.variant_key} rev {e.revision_no}</div>
            <h2 style={{ margin: '6px 0' }}>{e.exception_key} · {money(e.amount)}</h2>
            <div>{stateTag(e.run_state)} <span className="muted small">first seen in run {e.first_seen_run_id} · shape {e.shape_code} · severity {e.severity} · tolerance {e.tolerance}</span></div>
            <p className="small" style={{ lineHeight: 1.5 }}>{e.finds}{e.why_it_matters ? ` — ${e.why_it_matters}` : ''}</p>

            {last && (
              <div className="card section">
                <div className="tile-h"><b>AI answer</b>
                  <span>{last.claims_passed === 'Y' ? <span className="tag ok">claims passed</span> : <span className="tag bad">claims failed</span>}
                    {last.needs_investigation === 'Y' && <span className="tag partly">needs a person</span>}
                    <span className="muted small"> attempt {last.attempt_no} · {last.model}</span></span></div>
                <p className="headline">{last.explanation}</p>
                <dl className="facts">
                  <dt>Cause</dt><dd>{(last.causes || []).map((c) => <div key={c.cause_code}><b>{c.cause_code}</b> {d.cause_names[c.cause_code]} <span className="muted">({c.confidence})</span> — {c.why}</div>)}</dd>
                  <dt>Fix</dt><dd>{(last.fixes || []).map((f) => <div key={f.fix_code}><b>{f.fix_code}</b> {d.fix_names[f.fix_code]} — {f.why}{f.journal_hint ? <div className="muted small">Journal: {f.journal_hint}</div> : null}</div>)}</dd>
                </dl>
                <h4 style={{ marginBottom: 4 }}>Claims checked by code</h4>
                <ul className="claims">{(last.claims || []).map((c, i) => (
                  <li key={i} className={c.passed ? 'claim-ok' : 'claim-bad'}>{c.text || `${c.kind} ${c.source}`}
                    <span className="proof">{c.kind} · {c.source}{c.row ? ` row ${c.row}` : ''}{c.column ? ` · ${c.column}` : ''} = {String(c.value)}
                      {c.actual !== undefined ? ` (found ${c.actual})` : ''}{c.why ? ` — ${c.why}` : ''}</span></li>))}</ul>
                {answers.length > 1 && (
                  <details><summary className="muted small">Attempt 1 (before the retry)</summary>
                    <p className="small">{answers[0].explanation}</p>
                    <ul className="claims">{(answers[0].claims_failed || []).map((c, i) => <li key={i} className="claim-bad">{c.why}</li>)}</ul></details>)}
              </div>)}

            <div className="card section">
              <h3 style={{ marginTop: 0 }}>Signals</h3>
              <table className="t"><tbody>{d.signals.map((s) => (
                <tr key={s.signal_code}><td className="nowrap"><b>{s.signal_code}</b> {s.name}</td><td>{sigTag(s.result_value)}</td>
                  <td className="num">{money(s.result_amount)}</td><td className="small mono">{s.ref_text}</td>
                  <td className="small muted">{s.detail ? Object.entries(s.detail).map(([k, v]) => `${k}: ${typeof v === 'object' ? JSON.stringify(v) : v}`).join(' · ') : ''}</td></tr>))}</tbody></table>
            </div>

            <div className="card section">
              <h3 style={{ marginTop: 0 }}>Evidence</h3>
              <div className="tabs">{d.evidence.map((x, i) => (
                <button key={x.evidence_id} className={ev === i ? 'on' : ''} onClick={() => setEv(i)}>
                  {x.origin === 'EXTRA' ? x.variant_key : x.evidence_code} {x.origin === 'EXTRA' && <span className="tag extra">AI</span>}
                  <span className="muted small"> {x.row_count ?? '—'}</span></button>))}</div>
              {cur && (<>
                <div className="small"><b>{cur.name}</b>{cur.variant_key && cur.origin !== 'EXTRA' ? ` · variant ${cur.variant_key}` : ''}
                  {cur.truncated_flag === 'Y' && <span className="tag partly">above the row cap: summary covers all rows</span>}
                  {cur.reason && <div className="muted">{cur.reason}</div>}</div>
                {cur.query_text && <pre className="sql">{cur.query_text}</pre>}
                {cur.summary && Object.keys(cur.summary).length > 0 && (
                  <div className="small muted" style={{ margin: '6px 0' }}>Summary: {cur.summary.status ? `${cur.summary.status} — ${cur.summary.reason}` :
                    `${cur.summary.rows} rows${cur.summary.net !== undefined ? ` · net ${money(cur.summary.net)}` : ''}`}</div>)}
                <RowsTable rows={cur.rows} />
              </>)}
            </div>

            <div className="card section">
              <h3 style={{ marginTop: 0 }}>Check row</h3>
              <dl className="facts">{Object.entries(e.row || {}).map(([k, v]) => <React.Fragment key={k}><dt>{k}</dt><dd className="mono">{String(v)}</dd></React.Fragment>)}</dl>
              {d.history.length > 1 && (<>
                <h4>Same key in earlier runs</h4>
                <table className="t"><tbody>{d.history.map((h) => <tr key={h.exception_id}><td>run {h.run_id}</td><td>{hhmm(h.started_at)}</td><td className="num">{money(h.amount)}</td><td>{stateTag(h.run_state)}</td></tr>)}</tbody></table></>)}
            </div>
          </>)}
      </div>
    </>
  )
}
