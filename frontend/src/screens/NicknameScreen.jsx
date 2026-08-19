import React, { useEffect, useState } from 'react'
import { getNicknames } from '../api/client.js'

const styles = {
  wrapper: {
    display: 'flex', flexDirection: 'column', alignItems: 'center',
    gap: '2rem', padding: '2rem',
  },
  title: { fontSize: '3rem', fontWeight: 800, color: '#7dd3fc', letterSpacing: 4 },
  subtitle: { color: '#94a3b8', fontSize: '1rem' },
  input: {
    padding: '0.75rem 1.25rem', fontSize: '1.1rem', borderRadius: 8,
    border: '2px solid #334155', background: '#1e293b', color: '#e0e0ff',
    outline: 'none', width: 260, textAlign: 'center',
  },
  btn: {
    padding: '0.75rem 2.5rem', fontSize: '1rem', fontWeight: 700,
    borderRadius: 8, border: 'none', cursor: 'pointer',
    background: 'linear-gradient(135deg, #3b82f6, #8b5cf6)',
    color: '#fff', letterSpacing: 1,
  },
  select: {
    padding: '0.75rem 1.25rem', fontSize: '1rem', borderRadius: 8,
    border: '2px solid #334155', background: '#1e293b', color: '#e0e0ff',
    width: 260, textAlign: 'center', cursor: 'pointer',
  },
  divider: { color: '#475569', fontSize: '0.85rem' },
  error: { color: '#f87171', fontSize: '0.9rem' },
}

export default function NicknameScreen({ onReady }) {
  const [nick, setNick] = useState('')
  const [existing, setExisting] = useState([])
  const [error, setError] = useState('')

  useEffect(() => {
    getNicknames().then(setExisting).catch(() => setExisting([]))
  }, [])

  const submit = () => {
    const trimmed = nick.trim()
    if (trimmed.length < 2) return setError('Nickname must be at least 2 characters.')
    if (trimmed.length > 20) return setError('Nickname must be 20 characters or fewer.')
    setError('')
    onReady(trimmed)
  }

  const handleKey = (e) => e.key === 'Enter' && submit()

  const pickExisting = (e) => {
    const val = e.target.value
    if (val) onReady(val)
  }

  return (
    <div style={styles.wrapper}>
      <div style={styles.title}>BREAKOUT</div>
      <div style={styles.subtitle}>Enter your nickname to play</div>

      <input
        style={styles.input}
        placeholder="Your nickname…"
        value={nick}
        maxLength={20}
        onChange={(e) => setNick(e.target.value)}
        onKeyDown={handleKey}
        autoFocus
      />
      {error && <div style={styles.error}>{error}</div>}
      <button style={styles.btn} onClick={submit}>PLAY</button>

      {existing.length > 0 && (
        <>
          <div style={styles.divider}>— or pick from leaderboard —</div>
          <select style={styles.select} defaultValue="" onChange={pickExisting}>
            <option value="" disabled>Choose a nickname…</option>
            {existing.map((n) => (
              <option key={n} value={n}>{n}</option>
            ))}
          </select>
        </>
      )}
    </div>
  )
}
