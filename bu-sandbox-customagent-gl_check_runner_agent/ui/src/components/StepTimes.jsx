import React from 'react'
import { fmtSecs } from '../api.jsx'

// The 6 main steps of a run: what each does and how long it took, then the total.
export default function StepTimes({ timings }) {
  if (!timings || !timings.length || timings[0].time_s === undefined) return null
  const steps = timings.filter((t) => t.step !== 'total')
  const total = timings.find((t) => t.step === 'total')
  return (
    <div className="steptimes">
      <table className="t">
        <thead><tr><th>Step</th><th>What it does</th><th className="num">Work done</th><th className="num">Time</th></tr></thead>
        <tbody>
          {steps.map((t) => (
            <tr key={t.step}>
              <td className="nowrap"><b>{t.step}.</b> {t.name}</td>
              <td className="muted">{t.about}</td>
              <td className="num nowrap muted">{fmtSecs(t.work_s ?? t.time_s)}</td>
              <td className="num nowrap">{fmtSecs(t.time_s)}</td>
            </tr>))}
          {total && <tr className="total-row"><td><b>Total time</b></td><td></td><td></td><td className="num nowrap"><b>{fmtSecs(total.time_s)}</b></td></tr>}
        </tbody>
      </table>
      <p className="muted small">Work done = the step's time added up over every exception. Steps 3 to 6 run for all exceptions at the same time, so Time is each step's share of that time.</p>
    </div>
  )
}
