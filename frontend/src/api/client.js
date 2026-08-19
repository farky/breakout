const BASE = '/api'

async function request(path, options = {}) {
  const res = await fetch(`${BASE}${path}`, {
    headers: { 'Content-Type': 'application/json', ...options.headers },
    ...options,
  })
  if (!res.ok) {
    const body = await res.text()
    throw new Error(`API ${res.status}: ${body}`)
  }
  // 204 No Content
  if (res.status === 204) return null
  return res.json()
}

/** Fetch full leaderboard (top 20 by default) */
export function getLeaderboard(limit = 20) {
  return request(`/leaderboard?limit=${limit}`)
}

/** Fetch all existing nicknames */
export function getNicknames() {
  return request('/players')
}

/**
 * Save a completed game session.
 * Creates the player automatically if nickname is new.
 */
export function saveSession(nickname, score, durationSeconds) {
  return request('/sessions', {
    method: 'POST',
    body: JSON.stringify({ nickname, score, durationSeconds }),
  })
}
