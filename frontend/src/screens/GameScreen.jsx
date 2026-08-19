import React, { useEffect, useRef, useState } from 'react'
import { GameEngine } from '../game/GameEngine.js'

const styles = {
  wrapper: {
    display: 'flex', flexDirection: 'column', alignItems: 'center',
    gap: '0.75rem', userSelect: 'none',
  },
  header: {
    display: 'flex', justifyContent: 'space-between', alignItems: 'center',
    width: '100%', maxWidth: 600, padding: '0 4px',
  },
  nick: { color: '#7dd3fc', fontWeight: 700 },
  score: { color: '#fbbf24', fontWeight: 700, fontSize: '1.1rem' },
  canvas: {
    border: '2px solid #1e293b', borderRadius: 8,
    maxWidth: '100%', cursor: 'none',
    boxShadow: '0 0 40px #1e3a5f',
  },
  hint: { color: '#475569', fontSize: '0.8rem' },
}

export default function GameScreen({ nickname, onGameOver }) {
  const canvasRef = useRef(null)
  const engineRef = useRef(null)
  const [score, setScore]   = useState(0)

  useEffect(() => {
    const canvas = canvasRef.current
    const engine = new GameEngine(canvas, setScore, onGameOver)
    engineRef.current = engine
    engine.start()

    return () => engine.destroy()
  }, [onGameOver])

  return (
    <div style={styles.wrapper}>
      <div style={styles.header}>
        <span style={styles.nick}>{nickname}</span>
        <span style={styles.score}>Score: {score.toLocaleString()}</span>
      </div>
      <canvas ref={canvasRef} style={styles.canvas} />
      <div style={styles.hint}>Move mouse to control the paddle</div>
    </div>
  )
}
