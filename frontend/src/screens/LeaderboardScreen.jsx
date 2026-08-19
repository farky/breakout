import React, { useEffect, useState } from 'react'
import { getLeaderboard } from '../api/client.js'

const styles = {
  wrapper: {
    display: 'flex', flexDirection: 'column', alignItems: 'center',
    gap: '1.5rem', padding: '2rem', minWidth: 380,
  },
  title: { fontSize: '2rem', fontWeight: 800, color: '#7dd3fc', letterSpacing: 3 },
  greeting: { color: '#94a3b8' },
  table: { width: '100%', borderCollapse: 'collapse', fontSize: '0.95rem' },
  th: {
    borderBottom: '2px solid #334155', padding: '0.5rem 1rem',
    color: '#64748b', textAlign: 'left',
  },
  td: { padding: '0.5rem 1rem', borderBottom: '1px solid #1e293b' },
  gold: { color: '#fbbf24', fontWeight: 700 },
  silver: { color: '#94a3b8', fontWeight: 700 },
  bronze: { color: '#d97706', fontWeight: 700 },
  btn: {
    marginTop: '0.5rem', padding: '0.85rem 3rem', fontSize: '1.1rem',
    fontWeight: 700, borderRadius: 8, border: 'none', cursor: 'pointer',
    background: 'linear-gradient(135deg, #22c55e, #16a34a)', color: '#fff',
    letterSpacing: 1,
  },
  empty: { color: '#475569' },
}

function rankColor(rank) {
  if (rank === 1) return styles.gold
  if (rank === 2) return styles.silver
  if (rank === 3) return styles.bronze
  return {}
}

function fmtDuration(secs) {
  const m = Math.floor(secs / 60)
  const s = secs % 60
  return `${m}:${String(s).padStart(2, '0')}`
}

export default function LeaderboardScreen({ nickname, onPlay }) {
  const [entries, setEntries] = useState([])
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    getLeaderboard(20)
      .then(setEntries)
      .catch(() => setEntries([]))
      .finally(() => setLoading(false))
  }, [])

  return (
    <div style={styles.wrapper}>
      <div style={styles.title}>LEADERBOARD</div>
      <div style={styles.greeting}>Ready, <strong>{nickname}</strong>?</div>

      {loading ? (
        <div style={styles.empty}>Loading…</div>
      ) : entries.length === 0 ? (
        <div style={styles.empty}>No games played yet — be the first!</div>
      ) : (
        <table style={styles.table}>
          <thead>
            <tr>
              <th style={styles.th}>#</th>
              <th style={styles.th}>Player</th>
              <th style={styles.th}>Score</th>
              <th style={styles.th}>Time</th>
            </tr>
          </thead>
          <tbody>
            {entries.map((e) => (
              <tr key={e.sessionId} style={e.nickname === nickname ? { background: '#1e3a5f' } : {}}>
                <td style={{ ...styles.td, ...rankColor(e.rank) }}>{e.rank}</td>
                <td style={{ ...styles.td, ...rankColor(e.rank) }}>{e.nickname}</td>
                <td style={styles.td}>{e.score.toLocaleString()}</td>
                <td style={styles.td}>{fmtDuration(e.durationSeconds)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      )}

      <button style={styles.btn} onClick={onPlay}>▶  START GAME</button>
    </div>
  )
}
