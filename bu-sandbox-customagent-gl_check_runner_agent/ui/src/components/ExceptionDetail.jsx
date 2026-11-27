import React, { useEffect, useState } from 'react'
import { api, money } from '../api.jsx'
import RowsTable from './RowsTable.jsx'

const SHAPES = { acct: 'an account balance', line: 'a journal line', journal: 'a journal', sldiff: 'a subledger difference',
  group: 'a group total', close: 'a close item', slitem: 'a subledger item' }
const sigTag = (v) => <span className={`tag ${String(v || '').toLowerCase()}`}>{v}</span>
export const firstSentence = (t) => {
  if (!t) return ''
  const m = /^(.+?[.!?])(\s|$)/.exec(String(t).trim())
  return (m ? m[1] : String(t)).replace(/\.$/, '')
}
// the explanation without the sentence already used as the title, split into short paragraphs
const bodyParas = (t, title) => {
  // split only where a sentence really ends (". " + capital), never inside 12,500,000.00
  const parts = String(t || '').trim().split(/(?<=[.!?])\s+(?=[A-Z(])/)
  const rest = parts.map((x) => x.trim()).filter(Boolean)
  if (rest.length && title && rest[0].replace(/\.$/, '') === title) rest.shift()
  const out = []
  for (let i = 0; i < rest.length; i += 2) out.push(rest.slice(i, i + 2).join(' '))
  return out
}
const CONF = { HIGH: 'High confidence', MEDIUM: 'Medium confidence', LOW: 'Low confidence' }

export const accountOf = (e) => e.account_number || (e.account ? `${e.company ? e.company + '-' : ''}${e.account}` : (e.group_value || e.item_ref || e.exception_key))

// Placeholder while an exception loads (same layout as the real panel)
export function DetailSkeleton() {
  return (
    <div className="xd card" aria-busy="true">
      <div className="sk sk-title" />
      <div className="xd-facts">
        {[0, 1, 2, 3].map((i) => <div key={i}><div className="sk sk-label" /><div className="sk sk-value" /></div>)}
      </div>
      <div className="xd-tabs">{[90, 80, 80, 70].map((w, i) => <span key={i} className="sk sk-tab" style={{ width: w }} />)}</div>
      <div className="xd-body">
        <div className="sk sk-label" />
        {[100, 96, 88, 60].map((w, i) => <div key={i} className="sk sk-line" style={{ width: `${w}%` }} />)}
      </div>
    </div>)
}

// One exception: AI answer · Claims · Evidence · Signals.
export default function ExceptionDetail({ id, onOpenRun }) {
  const [d, setD] = useState(null)
  const [err, setErr] = useState('')
  const [tab, setTab] = useState('ai')
  const [ev, setEv] = useState(0)
  useEffect(() => {
    if (!id) return
    setD(null); setErr(''); setEv(0)
    api.exception(id).then(setD).catch((e) => setErr(e.message))
  }, [id])

  if (!id) return <div className="xd card xd-empty"><p className="muted">Select an exception to see the AI answer, claims, evidence and signals.</p></div>
  if (err) return <div className="xd card"><div className="err">{err}</div></div>
  if (!d) return <DetailSkeleton />

  const e = d.exception
  const answers = d.answers || []
  const last = answers[answers.length - 1]
  const claims = last?.claims || []
  const okClaims = claims.filter((c) => c.passed).length
  const byRules = !last?.model || /^rules|^none/i.test(last.model)
  const std = d.evidence.filter((x) => x.origin !== 'EXTRA')
  const cur = d.evidence[ev]
  const title = e.run_state === 'CLEARED' ? `Cleared · ${e.check_name} · ${accountOf(e)}`
    : firstSentence(last?.explanation) || `${e.check_name} · ${accountOf(e)}`

  return (
    <div className="xd card">
      <h2 className="xd-title">{title}</h2>
      <div className="xd-facts">
        <div>
          <small>Account number</small>
          <b className="mono">{accountOf(e)}</b>
          {e.je_header_id ? <em>{e.je_name || 'JE ' + e.je_header_id}{e.je_line_num ? `, line ${e.je_line_num}` : ''}</em> : null}
        </div>
        <div>
          <small>Exception amount</small>
          <b className={Number(e.amount) < 0 ? 'neg' : ''}>{money(e.amount)}</b>
        </div>
        <div>
          <small>Check</small>
          <b>{e.check_code}</b>
          <em>{e.check_name}</em>
        </div>
        <div>
          <small>Period</small>
          <b className="nowrap">{e.period_name}</b>
          <em>{d.run?.ledger_name || e.ledger_id} · <a href="#" onClick={(x) => { x.preventDefault(); onOpenRun && onOpenRun(e.run_id) }}>run R-{e.run_id}</a></em>
        </div>
      </div>

      <div className="xd-tabs">
        {[['ai', 'AI answer'], ['claims', claims.length ? `Claims ${okClaims}/${claims.length}` : 'Claims'], ['evidence', 'Evidence'],
          ['signals', 'Signals']].map(([k, l]) =>
          <button key={k} className={tab === k ? 'on' : ''} onClick={() => setTab(k)}>{l}</button>)}
      </div>

      {tab === 'ai' && (
        <div className="xd-body">
          {e.run_state === 'CLEARED' ? <p className="muted">This item is no longer found by the check, so there is no answer for this run.</p>
            : !last ? <p className="muted">No AI answer saved for this exception yet.</p> : (
              <div className="ans">
                {bodyParas(last.explanation, title).length > 0 && (
                  <section>
                    <h4>Summary</h4>
                    {bodyParas(last.explanation, title).map((p, i) => <p key={i} className="ans-text">{p}</p>)}
                  </section>)}
                {(last.causes || []).length > 0 && (
                  <section>
                    <h4>Likely cause</h4>
                    {last.causes.map((c) => (
                      <div key={c.cause_code} className="ans-item">
                        <div className="ans-item-h"><b>{d.cause_names[c.cause_code] || c.cause_code}</b>
                          {c.confidence && <span className="ans-conf">{CONF[String(c.confidence).toUpperCase()] || c.confidence}</span>}</div>
                        {c.why && <p className="ans-text">{c.why.charAt(0).toUpperCase() + c.why.slice(1)}</p>}
                      </div>))}
                  </section>)}
                {(last.fixes || []).length > 0 && (
                  <section>
                    <h4>Suggested fix</h4>
                    {last.fixes.map((f) => (
                      <div key={f.fix_code} className="ans-item">
                        <div className="ans-item-h"><b>{d.fix_names[f.fix_code] || f.fix_code}</b></div>
                        {f.why && <p className="ans-text">{f.why.charAt(0).toUpperCase() + f.why.slice(1)}</p>}
                        {f.journal_hint && <div className="ans-hint"><small>Journal</small>{f.journal_hint}</div>}
                      </div>))}
                  </section>)}
                <p className="ans-by">Answered by {last.model}{answers.length > 1 ? ` · attempt ${last.attempt_no} of ${answers.length}` : ''}</p>
              </div>)}
        </div>)}

      {tab === 'claims' && (
        <div className="xd-body">
          {!last || !claims.length ? <p className="muted">No claims for this exception.</p> : (<>
            <p className="muted" style={{ marginTop: 0 }}>Every number and fact in the AI answer is checked against the evidence by code. {okClaims} of {claims.length} passed.</p>
            <ul className="claim-list">{claims.map((c, i) => (
              <li key={i} className={c.passed ? 'ok' : 'bad'}>
                <span className="claim-mark">{c.passed ? '✓' : '✗'}</span>
                <div><div>{c.text || `${c.kind} ${c.source}`}</div>
                  <div className="proof">{c.source}{c.row ? ` row ${c.row}` : ''}{c.column ? ` · ${c.column}` : ''} = {String(c.value)}
                    {c.actual !== undefined && String(c.actual) !== String(c.value) ? ` (found ${c.actual})` : ''}{c.why ? ` — ${c.why}` : ''}</div></div>
              </li>))}</ul>
            {answers.length > 1 && (
              <details className="small"><summary className="muted">Claims that failed on attempt 1 (before the retry)</summary>
                <ul className="claim-list">{(answers[0].claims_failed || []).map((c, i) => (
                  <li key={i} className="bad"><span className="claim-mark">✗</span><div>{c.why}</div></li>))}</ul></details>)}
          </>)}
        </div>)}

      {tab === 'evidence' && (
        <div className="xd-body">
          {!d.evidence.length ? <p className="muted">No evidence saved for this exception.</p> : (<>
            <div className="tabs" style={{ marginTop: 0 }}>{d.evidence.map((x, i) => (
              <button key={x.evidence_id} className={ev === i ? 'on' : ''} onClick={() => setEv(i)}>
                {x.origin === 'EXTRA' ? x.variant_key : x.evidence_code} {x.origin === 'EXTRA' && <span className="tag extra">AI</span>}
                <span className="muted small"> {x.row_count ?? '—'}</span></button>))}</div>
            {cur && (<>
              <div className="small"><b>{cur.name}</b>{cur.variant_key && cur.origin !== 'EXTRA' ? ` · variant ${cur.variant_key}` : ''}
                {cur.truncated_flag === 'Y' && <span className="tag partly">above the row cap: summary covers all rows</span>}
                {cur.reason && <div className="muted">{cur.reason}</div>}</div>
              {cur.query_text && <details><summary className="muted small">SQL</summary><pre className="sql">{cur.query_text}</pre></details>}
              {cur.summary && Object.keys(cur.summary).length > 0 && (
                <div className="small muted" style={{ margin: '6px 0' }}>Summary: {cur.summary.status ? `${cur.summary.status} — ${cur.summary.reason}` :
                  `${cur.summary.rows} rows${cur.summary.net !== undefined ? ` · net ${money(cur.summary.net)}` : ''}`}</div>)}
              <RowsTable rows={cur.rows} />
            </>)}
          </>)}
          <h4 className="xd-h">Details</h4>
          <dl className="facts">
            <dt>Check type</dt><dd>{e.type_code}{e.variant_key && e.variant_key !== 'BASE' ? ` / ${e.variant_key}` : ''} · rev {e.revision_no} · {SHAPES[e.shape_code] || e.shape_code}</dd>
            <dt>Exception key</dt><dd className="mono">{e.exception_key}</dd>
            <dt>Evidence used</dt><dd>{std.map((x) => `${x.evidence_code} ${x.name !== x.evidence_code ? x.name : ''}`.trim()).join(', ') || '—'}</dd>
          </dl>
          <h4 className="xd-h">The row the check returned</h4>
          <dl className="facts">{Object.entries(e.row || {}).map(([k, v]) => <React.Fragment key={k}><dt>{k}</dt><dd className="mono">{String(v)}</dd></React.Fragment>)}</dl>
        </div>)}

      {tab === 'signals' && (
        <div className="xd-body">
          {!d.signals.length ? <p className="muted">No signals saved for this exception.</p> : (
            <table className="t"><thead><tr><th>Signal</th><th>Result</th><th className="num">Amount</th><th>Where</th><th>Detail</th></tr></thead>
              <tbody>{d.signals.map((s) => (
                <tr key={s.signal_code}><td className="nowrap"><b>{s.signal_code}</b> {s.name}</td><td>{sigTag(s.result_value)}</td>
                  <td className="num">{money(s.result_amount)}</td><td className="small mono">{s.ref_text}</td>
                  <td className="small muted">{s.detail ? Object.entries(s.detail).map(([k, v]) => `${k}: ${typeof v === 'object' ? JSON.stringify(v) : v}`).join(' · ') : ''}</td></tr>))}</tbody></table>)}
        </div>)}

    </div>
  )
}
