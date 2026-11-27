import React, { useState } from 'react'
import { download } from '../api.jsx'

// "Download Excel" for a run or a filtered exception list (check, account, exception, fix ...).
export default function DownloadButton({ url, label = 'Download Excel', className = 'btn ghost sm', disabled }) {
  const [busy, setBusy] = useState(false)
  const [err, setErr] = useState('')
  const go = async (ev) => {
    ev && ev.stopPropagation()
    setBusy(true); setErr('')
    try { await download(url) } catch (e) { setErr(e.message) }
    setBusy(false)
  }
  return (
    <span className="dl">
      <button className={className} disabled={busy || disabled} onClick={go} title="Excel: check, account, exception, fix">
        <span className="dl-ico" aria-hidden="true">↓</span>{busy ? 'Preparing…' : label}</button>
      {err && <span className="bad-t small"> {err}</span>}
    </span>
  )
}
