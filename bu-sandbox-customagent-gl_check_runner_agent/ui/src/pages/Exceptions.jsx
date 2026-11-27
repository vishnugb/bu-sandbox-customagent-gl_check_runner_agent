import React, { useEffect, useMemo, useState } from 'react'
import { api, hhmm, money, xlsxUrl } from '../api.jsx'
import ExceptionDetail, { accountOf, DetailSkeleton } from '../components/ExceptionDetail.jsx'
import DownloadButton from '../components/DownloadButton.jsx'

// Exceptions from RAC_GL_AUDIT_EXCEPTIONS + the latest RAC_GL_AUDIT_AI_ANSWERS row, filtered by ledger,
// period, run and check. Left: the list. Right: AI answer and claims, evidence, signals, history and trace.
// Reversal and child journals are left out by the API.
export const EMPTY = { ledger: '', period: '', run: 'latest', check: '' }
const PAGE = 100                       // cards drawn at a time (thousands of exceptions stay fast)


export default function Exceptions({ initial, onChange, onOpenRun }) {
  const [f, setF] = useState({ ...EMPTY, ...(initial || {}) })
  const [opts, setOpts] = useState(null)
  const [data, setData] = useState(null)
  const [err, setErr] = useState('')
  const [sel, setSel] = useState(initial?.sel ? Number(initial.sel) : null)
  const [q, setQ] = useState('')
  const [shown, setShown] = useState(PAGE)

  useEffect(() => { api.exceptionFilters().then(setOpts).catch((e) => setErr(e.message)) }, [])
  useEffect(() => {        // a new redirect from Run now / Recent runs
    if (initial) { setF({ ...EMPTY, ...initial }); if (initial.sel) setSel(Number(initial.sel)) }
  }, [initial?.key])

  const params = { ledger_id: f.ledger, period_name: f.period, run: f.run, check_code: f.check, state: 'ACTIVE' }
  useEffect(() => {
    setData(null); setErr(''); setShown(PAGE)
    api.exceptions(params).then((d) => {
      setData(d)
      setSel((s) => (d.exceptions.some((x) => x.exception_id === s) ? s : d.exceptions[0]?.exception_id ?? null))
    }).catch((e) => setErr(e.message))
    onChange && onChange(f)
  }, [f.ledger, f.period, f.run, f.check])

  const set = (k, v) => setF((o) => {
    const n = { ...o, [k]: v }
    if ((k === 'ledger' || k === 'period') && /^\d+$/.test(String(o.run))) n.run = 'latest'
    if (k === 'ledger') n.period = ''
    if (k === 'run' && /^\d+$/.test(String(v))) {            // a run fixes its ledger and period
      const r = opts?.runs?.find((x) => String(x.run_id) === String(v))
      if (r) { n.ledger = String(r.ledger_id); n.period = r.period_name }
    }
    return n
  })

  const periods = useMemo(() => {
    const ls = opts?.ledgers || []
    const pick = f.ledger ? ls.filter((l) => String(l.ledger_id) === String(f.ledger)) : ls
    return [...new Set(pick.flatMap((l) => l.periods))]
  }, [opts, f.ledger])
  const runOpts = useMemo(() => (opts?.runs || []).filter((r) =>
    (!f.ledger || String(r.ledger_id) === String(f.ledger)) && (!f.period || r.period_name === f.period)), [opts, f.ledger, f.period])

  const rows = useMemo(() => {
    const all = data?.exceptions || []
    const t = q.trim().toLowerCase()
    return !t ? all : all.filter((e) => [e.check_code, e.check_name, e.exception_key, accountOf(e), e.je_name, e.explanation]
      .some((v) => v && String(v).toLowerCase().includes(t)))
  }, [data, q])

  const runs = data?.runs || []
  const one = runs.length === 1 ? runs[0] : null
  const ledgerOfRun = Object.fromEntries(runs.map((r) => [r.run_id, r.ledger_name || r.ledger_id]))
  useEffect(() => { setShown(PAGE) }, [q])

  return (
    <>
      <div className="x-head">
        <div>
          <h1 className="page" style={{ marginBottom: 6 }}>Exceptions</h1>
          <p className="lead" style={{ marginBottom: 0 }}>
            {!data ? <span className="sk sk-lead" />
              : <>{one ? `${one.ledger_name || one.ledger_id} · ${one.period_name} · ` : ''}{data.count.toLocaleString('en-US')} exception{data.count === 1 ? '' : 's'}</>}

          </p>
        </div>
        {/* <div className="x-actions">
          {one && <button className="btn ghost sm" onClick={() => onOpenRun(one.run_id)}>Open run R-{one.run_id}</button>}
          <DownloadButton url={xlsxUrl.list(params)} className="btn dark sm" disabled={!data || !data.count} />
        </div> */}
      </div>

      <div className="filters x-filters">
        <select className="select" value={f.ledger} onChange={(e) => set('ledger', e.target.value)} title="Ledger">
          <option value="">All ledgers</option>
          {(opts?.ledgers || []).map((l) => <option key={l.ledger_id} value={l.ledger_id}>{l.name} ({l.ledger_id})</option>)}</select>
        <select className="select" value={f.period} onChange={(e) => set('period', e.target.value)} title="Period">
          <option value="">All periods</option>{periods.map((p) => <option key={p}>{p}</option>)}</select>
        <select className="select" value={f.run} onChange={(e) => set('run', e.target.value)} title="Run">
          <option value="latest">Latest run</option><option value="all">All runs</option>
          {runOpts.map((r) => <option key={r.run_id} value={r.run_id}>R-{r.run_id} · {r.period_name} · {hhmm(r.started_at)} · {r.status}</option>)}
          {/^\d+$/.test(String(f.run)) && !runOpts.some((r) => String(r.run_id) === String(f.run)) && <option value={f.run}>R-{f.run}</option>}</select>
        <select className="select" value={f.check} onChange={(e) => set('check', e.target.value)} title="Check">
          <option value="">All checks</option>
          {(opts?.checks || []).map((c) => <option key={c.check_code} value={c.check_code}>{c.check_code} · {c.name}</option>)}</select>
        <input className="input x-search" placeholder="Search account number, check…" value={q} onChange={(e) => setQ(e.target.value)} />
        {(f.ledger || f.period || f.run !== 'latest' || f.check || q) &&
          <button className="btn ghost sm" onClick={() => { setF(EMPTY); setQ('') }}>Clear filters</button>}
      </div>
      {err && <div className="err">{err}</div>}

      <div className="x-grid">
        <div className="x-list">
          {!data ? [0, 1, 2, 3, 4].map((i) => (
              <div key={i} className="xc sk-card" aria-busy="true">
                <div className="xc-top"><span className="sk sk-code" /><span className="sk sk-amt" /></div>
                <div className="sk sk-line" style={{ width: '78%', marginTop: 12 }} />
                <div className="sk sk-line" style={{ width: '56%' }} />
              </div>))
            : !rows.length ? <div className="xc x-none">No exceptions for these filters.</div>
            : rows.slice(0, shown).map((e) => (
              <div key={e.exception_id} className={`xc ${sel === e.exception_id ? 'on' : ''}`} onClick={() => setSel(e.exception_id)}>
                <div className="xc-top"><span className="mono">{e.check_code}</span>
                  <b className={`num ${Number(e.amount) < 0 ? 'neg' : ''}`}>{money(e.amount)}</b></div>
                <div className="xc-title">{e.check_name}</div>
                <div className="xc-acct mono">{accountOf(e)}</div>
                {e.je_header_id ? <div className="muted small">Journal {e.je_name || e.je_header_id}{e.je_line_num ? `, line ${e.je_line_num}` : ''}</div> : null}
                {runs.length > 1 && <div className="muted small">{e.period_name} · {ledgerOfRun[e.run_id]}</div>}
              </div>))}
          {data && rows.length > shown && (
            <button className="btn ghost x-more" onClick={() => setShown((n) => n + PAGE)}>
              Show more ({(rows.length - shown).toLocaleString('en-US')} left)</button>)}
        </div>
        {!data ? <DetailSkeleton /> : rows.length ? <ExceptionDetail id={sel} onOpenRun={onOpenRun} />
          : <div className="xd card xd-empty"><p className="muted">Nothing to show for these filters.</p></div>}
      </div>
    </>
  )
}
