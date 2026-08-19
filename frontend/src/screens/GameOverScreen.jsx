import React, { useEffect, useState } from 'react'
import { saveSession } from '../api/client.js'

const styles = {
  wrapper: {
    display: 'flex', flexDirection: 'column', alignItems: 'center',
    gap: '1.5rem', padding: '2rem',
  },
  title: { fontSize: '2.5rem', fontWeight: 800, color: '#ef4444', letterSpacing: 4 },
  score: { fontSize: '3rem', fontWeight: 900, color: '#fbbf24' },
  label: { color: '#94a3b8', fontSize: '0.9rem', marginTop: '-1rem' },
  info: { color: '#64748b', fontSize: '0.9rem' },
  saved: { color: '#22c55e', fontSize: '0.9rem' },
  error: { color: '#f87171', fontSize: '0.9rem' },
  btn: {
    padding: '0.85rem 3rem', fontSize: '1.1rem', fontWeight: 700,
    borderRadius: 8, border: 'none', cursor: 'pointer',
    background: 'linear-gradient(135deg, #3b82f6, #8b5cf6)', color: '#fff',
    letterSpacing: 1,
  },
}

function fmtDuration(secs) {
  const m = Math.floor(secs / 60)
  const s = secs % 60
  return `${m}m ${s}s`
}

export default function GameOverScreen({ nickname, result, onPlayAgain }) {
  const [status, setStatus] = useState('saving') // 'saving' | 'saved' | 'error'

  useEffect(() => {
    if (!result) return
    saveSession(nickname, result.score, result.durationSeconds)
      .then(() => setStatus('saved'))
      .catch(() => setStatus('error'))
  }, [nickname, result])

  return (
    <div style={styles.wrapper}>
      <div style={styles.title}>GAME OVER</div>

      <div style={styles.score}>{result?.score?.toLocaleString() ?? 0}</div>
      <div style={styles.label}>FINAL SCORE</div>

      <div style={styles.info}>
        {nickname} · {fmtDuration(result?.durationSeconds ?? 0)}
      </div>

      {status === 'saving' && <div style={styles.info}>Saving score…</div>}
      {status === 'saved'  && <div style={styles.saved}>✓ Score saved to leaderboard</div>}
      {status === 'error'  && <div style={styles.error}>⚠ Could not save score (server unreachable)</div>}

      <button style={styles.btn} onClick={onPlayAgain}>
        VIEW LEADERBOARD
      </button>
    </div>
  )
}
