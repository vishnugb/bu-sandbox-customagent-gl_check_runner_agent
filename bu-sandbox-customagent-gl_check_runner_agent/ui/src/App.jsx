import React, { useEffect, useState } from 'react'
import { api } from './api.jsx'
import RunNow from './pages/RunNow.jsx'
import RunDetail from './pages/RunDetail.jsx'
import Exceptions from './pages/Exceptions.jsx'
import ExceptionDrawer from './components/ExceptionDrawer.jsx'

const NAV = [
  { k: 'run', label: 'Run now' },
  { k: 'exceptions', label: 'Exceptions' },
]

// #view=exceptions&ledger=2021&period=OCT-26&run=5&check=CHK-06 <-> Exceptions page filters
const X_KEYS = ['ledger', 'period', 'run', 'check', 'sel']
const xHash = (f) => 'view=exceptions' + X_KEYS.filter((k) => f[k] !== undefined && f[k] !== '' && !(k === 'run' && f[k] === 'latest')
  && !(k === 'state' && f[k] === 'ACTIVE')).map((k) => `&${k}=${encodeURIComponent(f[k])}`).join('')

export default function App() {
  const [page, setPage] = useState('run')
  const [meta, setMeta] = useState(null)
  const [err, setErr] = useState('')
  const [runId, setRunId] = useState(null)
  const [openExc, setOpenExc] = useState(null)
  const [xInit, setXInit] = useState(null)       // filters handed to the Exceptions page (redirects)

  const loadMeta = () => api.meta().then((m) => { setMeta(m); setErr('') }).catch((e) => setErr(e.message))
  useEffect(() => {
    loadMeta()
    const h = new URLSearchParams(window.location.hash.slice(1))
    if (h.get('view') === 'exceptions') {
      const f = { key: Date.now() }
      X_KEYS.forEach((k) => { if (h.get(k)) f[k] = h.get(k) })
      setXInit(f); setPage('exceptions')
      return
    }
    if (h.get('run')) { setRunId(Number(h.get('run'))); setPage('detail') }
    if (h.get('exc')) setOpenExc(Number(h.get('exc')))
  }, [])

  const openRun = (id) => { setRunId(id); setPage('detail'); window.location.hash = `run=${id}`; window.scrollTo(0, 0) }
  const go = (k) => {
    setPage(k); window.scrollTo(0, 0)
    if (k === 'exceptions') { setXInit({ key: Date.now() }); window.location.hash = 'view=exceptions' } else window.location.hash = ''
  }
  // Run now / Recent runs / run page -> Exceptions page filtered on that ledger, period and run
  const openExceptions = (f) => {
    const x = { ledger: f.ledger != null ? String(f.ledger) : '', period: f.period || '', run: f.run != null ? String(f.run) : 'latest',
      check: f.check || '', key: Date.now() }
    setXInit(x); setPage('exceptions'); window.location.hash = xHash(x); window.scrollTo(0, 0)
  }

  return (
    <div className="app">
      <header className="top">
        <div className="top-in">
          <div className="brandline">
            <span className="logo">{meta?.brand || 'RICOH'}</span>
            <span className="brand-sep" />
            <span className="apptitle"><small>Finance AI</small>GL Audit · Check Runner</span>
          </div>
          <nav className="topnav">
            {NAV.map((n) => (
              <button key={n.k} className={page === n.k || (n.k === 'run' && page === 'detail') ? 'on' : ''}
                onClick={() => go(n.k)}>{n.label}
                {n.k === 'exceptions' && meta?.last_run_exceptions > 0 && <span className="badge" title="New and open exceptions of the last finished run">{meta.last_run_exceptions}</span>}</button>
            ))}
          </nav>
          <div className="topright">
            {meta && (meta.demo_mode ? <span className="pill demo">Sample data</span> : <span className="pill live">Live EBS</span>)}
            {meta && <span className="pill" title="Investigator model">AI · {meta.llm.configured ? meta.llm.model : 'rules only'}</span>}
          </div>
        </div>
      </header>
      <main className="main">
        {err && <div className="err">Cannot reach the Check Runner API: {err}. Run <code>python main.py --check-setup</code>.</div>}
        {meta && Object.keys(meta.errors || {}).length > 0 && (
          <div className="err"><b>Some data could not be read</b>
            <ul>{Object.entries(meta.errors).map(([k, v]) => <li key={k}><b>{k}:</b> {v}</li>)}</ul></div>
        )}
        {page === 'run' && <RunNow meta={meta} onDone={loadMeta} onOpenRun={openRun} onOpenExceptions={openExceptions} />}
        {page === 'exceptions' && <Exceptions initial={xInit} onOpenRun={openRun}
          onChange={(f) => { if (window.location.hash.includes('view=exceptions') || !window.location.hash) window.history.replaceState(null, '', '#' + xHash(f)) }} />}
        {page === 'detail' && runId && <RunDetail runId={runId} onOpen={setOpenExc} onBack={() => go('run')} onOpenExceptions={openExceptions} />}
      </main>
      <footer className="foot-bar"><span>{meta?.brand || 'RICOH'} · GL Audit Check Runner{meta?.version ? ` · ${meta.version}` : ''}</span>
        <span>Every AI answer is checked against the evidence by code</span></footer>
      {openExc && <ExceptionDrawer id={openExc} onClose={() => setOpenExc(null)} />}
    </div>
  )
}
