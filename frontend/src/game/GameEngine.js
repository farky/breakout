/**
 * Breakout Game Engine
 *
 * Runs entirely on an HTML5 Canvas using requestAnimationFrame.
 * Designed to be controlled by GameScreen.jsx via start() / destroy().
 *
 * Scoring:
 *   - Each brick destroyed → Math.floor(currentSpeed * 10) points
 *   - Speed increases every SPEED_STEP bricks destroyed
 *
 * Game over: ball misses the paddle (goes below canvas).
 */

const BRICK_ROWS    = 6
const BRICK_COLS    = 10
const BRICK_H       = 22
const BRICK_GAP     = 4
const PADDLE_H      = 12
const PADDLE_W_INIT = 100
const BALL_R        = 8
const BALL_SPEED    = 5        // initial px/frame
const SPEED_INC     = 0.4      // added to speed every SPEED_STEP bricks
const SPEED_STEP    = 5        // bricks per speed bump
const FPS_CAP       = 60

// Brick colour palette per row
const ROW_COLORS = [
  '#ef4444', '#f97316', '#eab308',
  '#22c55e', '#3b82f6', '#8b5cf6',
]

export class GameEngine {
  constructor(canvas, onScoreUpdate, onGameOver) {
    this.canvas        = canvas
    this.ctx           = canvas.getContext('2d')
    this.onScoreUpdate = onScoreUpdate
    this.onGameOver    = onGameOver

    this._resize()
    this._initState()

    // Mouse / touch controls
    this._onMouseMove  = this._onMouseMove.bind(this)
    this._onTouchMove  = this._onTouchMove.bind(this)
    canvas.addEventListener('mousemove', this._onMouseMove)
    canvas.addEventListener('touchmove', this._onTouchMove, { passive: true })

    this._rafId    = null
    this._lastTime = null
    this._running  = false
  }

  // ── Public API ────────────────────────────────────────────────────────────

  start() {
    this._running = true
    this._lastTime = performance.now()
    this._rafId = requestAnimationFrame(this._loop.bind(this))
  }

  destroy() {
    this._running = false
    if (this._rafId) cancelAnimationFrame(this._rafId)
    this.canvas.removeEventListener('mousemove', this._onMouseMove)
    this.canvas.removeEventListener('touchmove', this._onTouchMove)
  }

  // ── State initialisation ──────────────────────────────────────────────────

  _resize() {
    // Keep canvas size fixed at 600×500; CSS can scale it
    this.W = 600
    this.H = 500
    this.canvas.width  = this.W
    this.canvas.height = this.H
  }

  _initState() {
    const { W, H } = this

    // Bricks
    const brickW = (W - BRICK_GAP) / BRICK_COLS - BRICK_GAP
    this.bricks = []
    for (let r = 0; r < BRICK_ROWS; r++) {
      for (let c = 0; c < BRICK_COLS; c++) {
        this.bricks.push({
          x:     BRICK_GAP + c * (brickW + BRICK_GAP),
          y:     40 + r * (BRICK_H + BRICK_GAP),
          w:     brickW,
          h:     BRICK_H,
          alive: true,
          color: ROW_COLORS[r],
        })
      }
    }
    this.brickW = brickW

    // Paddle
    this.paddle = {
      x: (W - PADDLE_W_INIT) / 2,
      y: H - 30,
      w: PADDLE_W_INIT,
      h: PADDLE_H,
    }

    // Ball — start just above paddle
    this.ball = {
      x:  W / 2,
      y:  this.paddle.y - BALL_R - 2,
      vx: BALL_SPEED * (Math.random() > 0.5 ? 1 : -1),
      vy: -BALL_SPEED,
    }

    this.speed        = BALL_SPEED
    this.score        = 0
    this.bricksHit    = 0
    this.startTime    = Date.now()
    this.gameOver     = false
  }

  // ── Game loop ─────────────────────────────────────────────────────────────

  _loop(timestamp) {
    if (!this._running) return

    const elapsed = timestamp - this._lastTime
    // Cap to ~60 fps; skip if tab was backgrounded
    if (elapsed < 1000 / FPS_CAP) {
      this._rafId = requestAnimationFrame(this._loop.bind(this))
      return
    }
    this._lastTime = timestamp

    this._update()
    this._draw()

    if (!this.gameOver) {
      this._rafId = requestAnimationFrame(this._loop.bind(this))
    }
  }

  _update() {
    if (this.gameOver) return
    const { ball, paddle, W, H } = this

    // Move ball
    ball.x += ball.vx
    ball.y += ball.vy

    // Wall bounces — left / right
    if (ball.x - BALL_R < 0) {
      ball.x  = BALL_R
      ball.vx = Math.abs(ball.vx)
    } else if (ball.x + BALL_R > W) {
      ball.x  = W - BALL_R
      ball.vx = -Math.abs(ball.vx)
    }

    // Ceiling
    if (ball.y - BALL_R < 0) {
      ball.y  = BALL_R
      ball.vy = Math.abs(ball.vy)
    }

    // Paddle collision
    if (
      ball.vy > 0 &&
      ball.y + BALL_R >= paddle.y &&
      ball.y + BALL_R <= paddle.y + paddle.h &&
      ball.x >= paddle.x &&
      ball.x <= paddle.x + paddle.w
    ) {
      // Angle based on hit position relative to paddle centre
      const hitPos   = (ball.x - (paddle.x + paddle.w / 2)) / (paddle.w / 2)
      const angle    = hitPos * (Math.PI / 3)   // ±60°
      const speed    = Math.hypot(ball.vx, ball.vy)
      ball.vx        = speed * Math.sin(angle)
      ball.vy        = -Math.abs(speed * Math.cos(angle))
      ball.y         = paddle.y - BALL_R - 1
    }

    // Brick collisions
    for (const brick of this.bricks) {
      if (!brick.alive) continue
      if (this._intersects(ball, brick)) {
        brick.alive = false
        this.bricksHit++

        // Points scale with current speed
        const pts = Math.floor(this.speed * 10)
        this.score += pts
        this.onScoreUpdate(this.score)

        // Speed bump
        if (this.bricksHit % SPEED_STEP === 0) {
          this.speed += SPEED_INC
          const s = Math.hypot(ball.vx, ball.vy)
          const factor = this.speed / s
          ball.vx *= factor
          ball.vy *= factor
        }

        // Reflect — determine which face was hit
        const overlapX = Math.min(
          ball.x + BALL_R - brick.x,
          brick.x + brick.w - (ball.x - BALL_R)
        )
        const overlapY = Math.min(
          ball.y + BALL_R - brick.y,
          brick.y + brick.h - (ball.y - BALL_R)
        )
        if (overlapX < overlapY) ball.vx = -ball.vx
        else                     ball.vy = -ball.vy

        break // one brick per frame keeps physics sane
      }
    }

    // All bricks cleared → you win (treat like game over with full score)
    if (this.bricks.every((b) => !b.alive)) {
      this._endGame()
      return
    }

    // Ball lost
    if (ball.y - BALL_R > H) {
      this._endGame()
    }
  }

  _intersects(ball, brick) {
    const closestX = Math.max(brick.x, Math.min(ball.x, brick.x + brick.w))
    const closestY = Math.max(brick.y, Math.min(ball.y, brick.y + brick.h))
    const dx = ball.x - closestX
    const dy = ball.y - closestY
    return dx * dx + dy * dy < BALL_R * BALL_R
  }

  _endGame() {
    this.gameOver = true
    this._running = false
    const duration = Math.floor((Date.now() - this.startTime) / 1000)
    this.onGameOver({ score: this.score, durationSeconds: duration })
  }

  // ── Drawing ───────────────────────────────────────────────────────────────

  _draw() {
    const { ctx, W, H, ball, paddle } = this

    // Background
    ctx.fillStyle = '#0a0a1a'
    ctx.fillRect(0, 0, W, H)

    // Score display
    ctx.fillStyle  = '#64748b'
    ctx.font       = '14px monospace'
    ctx.textAlign  = 'left'
    ctx.fillText(`SCORE  ${this.score}`, 10, 20)
    ctx.textAlign  = 'right'
    ctx.fillText(`SPEED  ${this.speed.toFixed(1)}x`, W - 10, 20)

    // Bricks
    for (const b of this.bricks) {
      if (!b.alive) continue
      ctx.fillStyle = b.color
      ctx.beginPath()
      ctx.roundRect(b.x, b.y, b.w, b.h, 4)
      ctx.fill()
    }

    // Paddle
    const grad = ctx.createLinearGradient(paddle.x, paddle.y, paddle.x, paddle.y + paddle.h)
    grad.addColorStop(0, '#7dd3fc')
    grad.addColorStop(1, '#3b82f6')
    ctx.fillStyle = grad
    ctx.beginPath()
    ctx.roundRect(paddle.x, paddle.y, paddle.w, paddle.h, PADDLE_H / 2)
    ctx.fill()

    // Ball
    const ballGrad = ctx.createRadialGradient(ball.x - 2, ball.y - 2, 1, ball.x, ball.y, BALL_R)
    ballGrad.addColorStop(0, '#ffffff')
    ballGrad.addColorStop(1, '#7dd3fc')
    ctx.fillStyle = ballGrad
    ctx.beginPath()
    ctx.arc(ball.x, ball.y, BALL_R, 0, Math.PI * 2)
    ctx.fill()
  }

  // ── Controls ──────────────────────────────────────────────────────────────

  _onMouseMove(e) {
    const rect = this.canvas.getBoundingClientRect()
    const scaleX = this.W / rect.width
    const mouseX = (e.clientX - rect.left) * scaleX
    this._movePaddle(mouseX)
  }

  _onTouchMove(e) {
    const rect  = this.canvas.getBoundingClientRect()
    const scaleX = this.W / rect.width
    const touchX = (e.touches[0].clientX - rect.left) * scaleX
    this._movePaddle(touchX)
  }

  _movePaddle(centerX) {
    const { paddle, W } = this
    paddle.x = Math.max(0, Math.min(W - paddle.w, centerX - paddle.w / 2))
  }
}
