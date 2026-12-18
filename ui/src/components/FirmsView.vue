<script setup>
// A firm cohort from the Rust core: every firm's log mass over time leaves a faint trace; the
// living firms are the dots at the front. A firm below the line dies there: an accent dot that
// fades. The facts (alive, hazard, plateau) come from the core.
import { onBeforeUnmount, onMounted, watch } from 'vue'
import { Firms } from '../wasm/webcore.js'
import { fill } from '../content.js'
import { linear, logScale, palette, reducedMotion } from '../lib/views.js'
import { FONT, useCanvas } from '../composables/useCanvas.js'
import { watchRestart } from '../composables/watchRestart.js'
import { useRun } from '../composables/useRun.js'

const props = defineProps({ params: Object, ui: Object, lang: String, running: Boolean, run: Number, still: Boolean })
const emit = defineEmits(['state'])

const N = 400 // firms: enough for a cloud, few enough to stay smooth
const FLOOR = 0.25 // webcore's Firms floor: below it a firm dies
const T_MAX = 150 // webcore's Firms t_max
const SAMPLE = 10 // model steps per drawn sample (dt = 0.02)
const STEPS_PER_SECOND = 600
const FADE_MS = 900
const FACTS_MS = 250
const M = { top: 20, right: 14, bottom: 40, left: 44 }

const color = palette()
const { box, canvas, surface } = useCanvas(paint)
const { start, stop } = useRun()
const trails = document.createElement('canvas')

let firms = null
let history = [] // [{t, m}] per sample
let deathT = new Float64Array(N) // model time of death, NaN while alive
let deathWall = new Float64Array(N) // wall time of death, for the fade
let finished = false
let finishedAt = 0
let acc = 0
let lastFacts = 0
let scales = null

const yDomain = () => [0.05, props.params.b >= 1 ? 1e4 : 30]

function report() {
  emit('state', { facts: fill(props.ui.firmsFacts, JSON.parse(firms.facts(props.lang))), done: finished, count: firms.alive() })
}

/** Scales for the current box; the trace layer is redrawn from the history when the box changed. */
function layout(w, h, dpr) {
  if (scales?.w === w && scales?.h === h && scales?.dpr === dpr) return scales
  scales = { w, h, dpr, x: linear([0, T_MAX], [M.left, w - M.right]), y: logScale(yDomain(), [h - M.bottom, M.top]) }
  ;[trails.width, trails.height] = [Math.round(w * dpr), Math.round(h * dpr)]
  const tc = trails.getContext('2d')
  tc.setTransform(dpr, 0, 0, dpr, 0, 0)
  for (const s of history) trace(s)
  return scales
}

function trace({ t, m }) {
  const tc = trails.getContext('2d')
  tc.fillStyle = color.node
  tc.globalAlpha = 0.18
  const x = scales.x(t)
  for (let i = 0; i < m.length; i++) if (m[i] >= FLOOR) tc.fillRect(x - 0.75, scales.y(m[i]) - 0.75, 1.5, 1.5)
}

function sample(now) {
  const m = firms.masses()
  const t = firms.t()
  for (let i = 0; i < m.length; i++) {
    if (m[i] < FLOOR && Number.isNaN(deathT[i])) {
      deathT[i] = t
      deathWall[i] = now
    }
  }
  const s = { t, m }
  history.push(s)
  if (scales) trace(s)
}

function axes(ctx, w, h) {
  const { x, y } = scales
  const num = new Intl.NumberFormat(props.ui.locale, { maximumSignificantDigits: 2 }).format
  ctx.fillStyle = color.muted
  ctx.strokeStyle = color.hair
  ctx.lineWidth = 1
  ctx.textAlign = 'right'
  ctx.textBaseline = 'middle'
  const [lo, hi] = yDomain()
  for (let p = Math.ceil(Math.log10(lo)); p <= Math.log10(hi); p++) {
    const yy = Math.round(y(10 ** p)) + 0.5
    ctx.beginPath()
    ctx.moveTo(M.left, yy)
    ctx.lineTo(w - M.right, yy)
    ctx.stroke()
    ctx.fillText(num(10 ** p), M.left - 6, yy)
  }
  ctx.textAlign = 'center'
  ctx.textBaseline = 'top'
  for (let tt = 0; tt <= T_MAX; tt += 50) ctx.fillText(num(tt), x(tt), h - M.bottom + 6)
  ctx.textAlign = 'right'
  ctx.fillText(props.ui.time, w - M.right, h - 16)
  ctx.textAlign = 'left'
  ctx.textBaseline = 'top'
  ctx.fillText(props.ui.mass, 4, 0)
}

function paint(now = performance.now()) {
  const s = surface()
  if (!s || !firms) return
  const { ctx, w, h, dpr } = s
  const { x, y } = layout(w, h, dpr)
  axes(ctx, w, h)
  ctx.drawImage(trails, 0, 0, w, h)

  // the line: below it a firm dies
  const fy = Math.round(y(FLOOR)) + 0.5
  ctx.strokeStyle = color.ink
  ctx.lineWidth = 1.25
  ctx.setLineDash([5, 4])
  ctx.beginPath()
  ctx.moveTo(M.left, fy)
  ctx.lineTo(w - M.right, fy)
  ctx.stroke()
  ctx.setLineDash([])
  ctx.font = `600 ${FONT}`
  ctx.fillStyle = color.ink
  ctx.textAlign = 'right'
  ctx.textBaseline = 'bottom'
  ctx.fillText(props.ui.floor, w - M.right, fy - 4)
  ctx.font = FONT

  // the dead: an accent dot on the line that fades to grey
  for (let i = 0; i < N; i++) {
    if (Number.isNaN(deathT[i])) continue
    const age = now - deathWall[i]
    const fresh = Math.max(0, 1 - age / FADE_MS)
    ctx.fillStyle = fresh > 0 ? color.accent : color.faint
    ctx.globalAlpha = 0.35 + 0.65 * fresh
    ctx.beginPath()
    ctx.arc(x(deathT[i]), fy, 2 + 1.5 * fresh, 0, 2 * Math.PI)
    ctx.fill()
  }
  ctx.globalAlpha = 1

  // the living: the front of the cloud
  const last = history.at(-1)
  if (last) {
    ctx.fillStyle = color.node
    const xx = x(last.t)
    for (const m of last.m) {
      if (m < FLOOR) continue
      ctx.beginPath()
      ctx.arc(xx, y(m), 2.2, 0, 2 * Math.PI)
      ctx.fill()
    }
  }
}

function restart() {
  const { b, sigma } = props.params
  firms?.free()
  firms = new Firms(b, sigma, N, props.still ? 1 : 1 + Math.floor(Math.random() * 1e9))
  history = []
  deathT = new Float64Array(N).fill(NaN)
  deathWall = new Float64Array(N)
  finished = false
  acc = 0
  scales = null
  trails.getContext('2d').clearRect(0, 0, trails.width, trails.height)
  sample(performance.now())
  if (reducedMotion() || props.still) {
    while (!finished) {
      finished = firms.step(SAMPLE)
      sample(-Infinity) // at rest: every death has faded
    }
    report()
    stop()
    return paint()
  }
  report()
  start((dt, now) => {
    if (props.running) acc += dt * STEPS_PER_SECOND
    while (acc >= SAMPLE && !finished) {
      acc -= SAMPLE
      finished = firms.step(SAMPLE)
      sample(now)
      if (finished) finishedAt = now
    }
    paint(now)
    if (finished || now - lastFacts > FACTS_MS) {
      lastFacts = now
      report()
    }
    // keep painting until the last deaths have faded
    return !finished || now - finishedAt < FADE_MS
  })
}

onMounted(restart)
onBeforeUnmount(() => firms?.free())
watchRestart(props, restart)
watch(() => props.ui, () => firms && report())
</script>

<template>
  <div ref="box" class="relative h-full w-full">
    <canvas ref="canvas" role="img" :aria-label="ui.models.firms" class="absolute inset-0 h-full w-full" />
  </div>
</template>
