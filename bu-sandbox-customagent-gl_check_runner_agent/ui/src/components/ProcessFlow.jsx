import React from 'react'
import { fmtSecs } from '../api.jsx'

// average time of one AI call and how many calls OCI made us repeat (busy / timeout)
const aiSpeed = (s) => !s?.ai_calls ? '' : [`${s.ai_calls} AI call${s.ai_calls === 1 ? '' : 's'}`,
  s.batched ? `up to ${Math.max(1, Math.round(s.batched / s.ai_calls))} exceptions per call` : '',
  `about ${fmtSecs(s.ai_ms / s.ai_calls / 1000)} per call`,
  s.busy_retries ? `${s.busy_retries} repeated (AI busy or slow)` : ''].filter(Boolean).join(' · ')

// The 7 steps of a run, shown as a vertical flow of bubbles.
// Each step reads its live counters from GET /api/runs/{id}/progress (stages.<key>).
const STEPS = [
  { key: 'setup', title: 'Setting up',
    active: () => 'Reading the checks, SQL and settings…',
    done: (s) => s.note || 'Setup loaded' },
  { key: 'checks', title: 'Finding exceptions', counted: true,
    active: (s) => `Running the checks on EBS… ${s.done} of ${s.total ?? '?'}` + (s.exceptions ? ` · ${s.exceptions} found so far` : ''),
    done: (s) => s.note || `Found ${s.exceptions || 0} exceptions` },
  { key: 'evidence', title: 'Gathering evidence', counted: true,
    active: (s) => `Fetching the journal lines and balances… ${s.done} of ${s.total}`,
    done: (s) => `Evidence ready for ${s.done} exception${s.done === 1 ? '' : 's'}` },
  { key: 'signals', title: 'Working out signals', counted: true,
    active: (s) => `Looking for clues (manual, late, reversing…) ${s.done} of ${s.total}`,
    done: (s) => `Clues worked out for ${s.done} exception${s.done === 1 ? '' : 's'}` },
  { key: 'ai', title: 'AI investigating', counted: true, ai: true,
    active: (s) => [`Investigating… ${s.done} of ${s.total} exceptions explained`, aiSpeed(s)].filter(Boolean).join(' · '),
    done: (s) => [`${s.ai_answers || 0} explained by the AI`, s.rules_answers ? `${s.rules_answers} by rules` : '',
      s.retries ? `${s.retries} sent back once` : '', aiSpeed(s)].filter(Boolean).join(' · ') },
  { key: 'verify', title: 'Verifying the AI answers', counted: true,
    active: (s) => `Checking every number against the evidence… ${s.done} of ${s.total}`,
    done: (s) => `${s.done - (s.failed || 0)} of ${s.done} answers proved by code` },
  { key: 'save', title: 'Saving the results',
    active: () => 'Writing to the RAC_GL_AUDIT tables…',
    done: () => 'Saved' },
]

function Bubble({ step, s, last }) {
  const state = s?.state || 'pending'
  const counted = step.counted && s && s.total
  const pct = counted ? Math.min(100, Math.round((s.done / s.total) * 100)) : state === 'done' ? 100 : 0
  const text = state === 'active' ? step.active(s) : state === 'done' ? step.done(s)
    : state === 'skipped' ? (s?.note || 'Nothing to do') : state === 'error' ? (s?.note || 'Failed') : 'Waiting'
  const warn = s?.error && (state !== 'error') && (s.failed > 0)
  return (
    <div className={`pf-row ${state} ${step.ai ? 'ai' : ''}`}>
      <div className="pf-rail">
        <div className="pf-dot">
          {state === 'done' ? <svg viewBox="0 0 20 20" width="18" height="18"><path d="M5 10.5l3.2 3.2L15 7" fill="none" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" /></svg>
            : state === 'error' ? '!' : state === 'skipped' ? '–'
            : step.ai ? <span className="pf-ai">AI</span> : STEPS.indexOf(step) + 1}
          {state === 'active' && <span className="pf-spin" />}
        </div>
        {!last && <div className="pf-line"><span /></div>}
      </div>
      <div className="pf-card">
        <div className="pf-head">
          <b>{step.title}{state === 'active' ? '…' : ''}</b>
          <span className="pf-time">{s?.seconds != null && state !== 'pending' ? fmtSecs(s.seconds) : ''}</span>
        </div>
        <div className="pf-text">{text}</div>
        {step.counted && state !== 'pending' && state !== 'skipped' && s?.total > 0 &&
          <div className={`pf-bar ${state}`}><span style={{ width: `${pct}%` }} /></div>}
        {step.key === 'ai' && s?.batch_error &&
          <div className="pf-warn">{s.batch_failed ? `${s.batch_failed} batched call${s.batch_failed === 1 ? '' : 's'} failed - those exceptions were asked one by one. ` : ''}Reason: {s.batch_error}</div>}
        {(state === 'error' || warn) && s?.error &&
          <div className={state === 'error' ? 'pf-err' : 'pf-warn'}>
            {step.key === 'ai' ? `${s.failed} AI call${s.failed === 1 ? '' : 's'} failed - rules answers used. Reason: ` : ''}{s.error}</div>}
      </div>
    </div>
  )
}

export default function ProcessFlow({ progress }) {
  const st = progress?.stages || {}
  return (
    <div className="pf">
      {STEPS.map((step, i) => <Bubble key={step.key} step={step} s={st[step.key]} last={i === STEPS.length - 1} />)}
    </div>
  )
}
