import React from 'react'

const fmt = (v) => (typeof v === 'number' && !Number.isInteger(v) ? v.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
  : v === null || v === undefined ? '' : String(v))

export default function RowsTable({ rows, max = 500 }) {
  if (!rows || !rows.length) return <p className="muted small">No rows.</p>
  const cols = Object.keys(rows[0])
  return (
    <div className="scroll">
      <table className="t">
        <thead><tr><th>#</th>{cols.map((c) => <th key={c}>{c}</th>)}</tr></thead>
        <tbody>{rows.slice(0, max).map((r, i) => (
          <tr key={i}><td className="muted">{i + 1}</td>{cols.map((c) => <td key={c} className={typeof r[c] === 'number' ? 'num' : ''}>{fmt(r[c])}</td>)}</tr>))}</tbody>
      </table>
      {rows.length > max && <p className="muted small" style={{ padding: 8 }}>{rows.length - max} more rows saved.</p>}
    </div>
  )
}
