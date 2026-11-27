import React, { useEffect, useMemo, useState } from 'react'
import { api, money } from '../api.jsx'

// The exceptions of one run: check, account, amount and the AI answer. Nothing else.
export default function ExceptionList({ runId }) {
  const [rows, setRows] = useState(null)
  const [err, setErr] = useState('')
  const [check, setCheck] = useState('ALL')
  const [open, setOpen] = useState({})

  useEffect(() => {
    setRows(null); setErr('')
    api.run(runId).then((r) => setRows((r.exceptions || []).filter((e) => e.run_state !== 'CLEARED')))
      .catch((e) => setErr(e.message))
  }, [runId])

  const counts = useMemo(() => {
    const c = {}
    for (const e of rows || []) c[e.check_code] = (c[e.check_code] || 0) + 1
    return c
  }, [rows])

  if (err) return <div className="err">{err}</div>
  if (!rows) return <div className="muted" style={{ padding: 16 }}>Loading the exceptions…</div>
  if (!rows.length) return <div className="muted" style={{ padding: 16 }}>No exceptions in this run.</div>
  const shown = check === 'ALL' ? rows : rows.filter((e) => e.check_code === check)

  const account = (e) => e.account ? `${e.company ? e.company + '-' : ''}${e.account}` : (e.group_value || e.exception_key)

  return (
    <div className="xl">
      <div className="xl-chips">
        <button className={check === 'ALL' ? 'on' : ''} onClick={() => setCheck('ALL')}>All <b>{rows.length}</b></button>
        {Object.keys(counts).sort().map((c) => (
          <button key={c} className={check === c ? 'on' : ''} onClick={() => setCheck(c)}>{c} <b>{counts[c]}</b></button>))}
      </div>
      <div className="xl-table">
        <div className="xl-h"><span>Check</span><span>Account</span><span className="num">Exception amount</span><span>AI answer</span></div>
        {shown.map((e) => (
          <div key={e.exception_id} className="xl-r" onClick={() => setOpen((o) => ({ ...o, [e.exception_id]: !o[e.exception_id] }))}>
            <span><b>{e.check_code}</b><small>{e.check_name}</small></span>
            <span className="mono">{account(e)}</span>
            <span className={`num mono ${Number(e.amount) < 0 ? 'neg' : ''}`}>{money(e.amount)}</span>
            <span className={`xl-ai ${open[e.exception_id] ? 'open' : ''}`}>
              {e.explanation || <i className="muted">No answer yet</i>}
            </span>
          </div>))}
      </div>
      <div className="muted small" style={{ marginTop: 8 }}>Click a row to read the whole AI answer.</div>
    </div>
  )
}
