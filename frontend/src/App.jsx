import React, { useState } from 'react'
import NicknameScreen from './screens/NicknameScreen.jsx'
import LeaderboardScreen from './screens/LeaderboardScreen.jsx'
import GameScreen from './screens/GameScreen.jsx'
import GameOverScreen from './screens/GameOverScreen.jsx'

// Screen states: 'nickname' | 'leaderboard' | 'game' | 'gameover'
export default function App() {
  const [screen, setScreen] = useState('nickname')
  const [nickname, setNickname] = useState('')
  const [gameResult, setGameResult] = useState(null) // { score, durationSeconds }

  const handleNicknameReady = (nick) => {
    setNickname(nick)
    setScreen('leaderboard')
  }

  const handleStartGame = () => setScreen('game')

  const handleGameOver = (result) => {
    setGameResult(result)
    setScreen('gameover')
  }

  const handlePlayAgain = () => {
    setGameResult(null)
    setScreen('leaderboard')
  }

  return (
    <>
      {screen === 'nickname' && (
        <NicknameScreen onReady={handleNicknameReady} />
      )}
      {screen === 'leaderboard' && (
        <LeaderboardScreen
          nickname={nickname}
          onPlay={handleStartGame}
        />
      )}
      {screen === 'game' && (
        <GameScreen
          nickname={nickname}
          onGameOver={handleGameOver}
        />
      )}
      {screen === 'gameover' && (
        <GameOverScreen
          nickname={nickname}
          result={gameResult}
          onPlayAgain={handlePlayAgain}
        />
      )}
    </>
  )
}
