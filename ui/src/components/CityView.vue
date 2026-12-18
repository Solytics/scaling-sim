<script setup>
// A constructive city from the Rust core: people settle on the disc, roads (minimum spanning tree)
// join them in the order they were built, then everyone walks the travel budget; each step is one
// encounter. Walked roads keep a faint accent trace.
import { onBeforeUnmount, onMounted, watch } from 'vue'
import { City } from '../wasm/webcore.js'
import { fill } from '../content.js'
import { palette, reducedMotion } from '../lib/views.js'
import { useCanvas } from '../composables/useCanvas.js'
import { watchRestart } from '../composables/watchRestart.js'
import { useRun } from '../composables/useRun.js'

const props = defineProps({ params: Object, ui: Object, lang: String, running: Boolean, run: Number, still: Boolean })
const emit = defineEmits(['state'])

const BUDGET = 10 // travel budget per person, as in `make sim`
const SETTLE = 1.2 // seconds for the people
const BUILD = 2 // seconds for the roads
const STEP = 0.2 // seconds per walking step

const color = palette()
const { box, canvas, surface } = useCanvas(paint)
const { start, stop } = useRun()

let city = null
let pts = []
let edges = []
let paths = []
let radius = 1
let t = 0 // animation seconds
let total = 0

const done = () => t >= total
const report = () => emit('state', { facts: fill(props.ui.cityFacts, JSON.parse(city.facts(props.lang))), done: done() })
const clamp01 = (x) => Math.min(Math.max(x, 0), 1)

function paint() {
  const s = surface()
  if (!s || !city) return
  const { ctx, w, h } = s
  const f = Math.min(1.6, Math.max(1, Math.min(w, h) / 320))
  const k = (Math.min(w, h) / 2 - 10 * f) / radius
  const P = (i) => [w / 2 + k * pts[2 * i], h / 2 + k * pts[2 * i + 1]]
  const n = pts.length / 2

  ctx.lineCap = 'round'
  ctx.strokeStyle = color.link
  ctx.lineWidth = 1.25 * f
  ctx.beginPath()
  const built = Math.floor((edges.length / 2) * clamp01((t - SETTLE) / BUILD))
  for (let e = 0; e < built; e++) {
    ctx.moveTo(...P(edges[2 * e]))
    ctx.lineTo(...P(edges[2 * e + 1]))
  }
  ctx.stroke()

  const steps = Math.max(0, (t - SETTLE - BUILD) / STEP)
  if (steps > 0) {
    // walked stretches: faint accent, darker where many walked
    ctx.strokeStyle = color.accent
    ctx.globalAlpha = 0.12
    ctx.lineWidth = 1.5 * f
    ctx.beginPath()
    for (const p of paths) {
      ctx.moveTo(...P(p[0]))
      const last = Math.min(Math.floor(steps), p.length - 1)
      for (let i = 1; i <= last; i++) ctx.lineTo(...P(p[i]))
    }
    ctx.stroke()
    ctx.globalAlpha = 1
  }

  ctx.fillStyle = color.node
  const settled = Math.ceil(n * clamp01(t / SETTLE))
  for (let i = 0; i < settled; i++) {
    const [x, y] = P(i)
    ctx.beginPath()
    ctx.arc(x, y, 2 * f, 0, 2 * Math.PI)
    ctx.fill()
  }

  if (steps > 0 && !done()) {
    ctx.fillStyle = color.accent
    for (const p of paths) {
      const i = Math.min(Math.floor(steps), p.length - 1)
      const j = Math.min(i + 1, p.length - 1)
      const u = steps - Math.floor(steps)
      const [x0, y0] = P(p[i])
      const [x1, y1] = P(p[j])
      ctx.beginPath()
      ctx.arc(x0 + (x1 - x0) * u, y0 + (y1 - y0) * u, 2.6 * f, 0, 2 * Math.PI)
      ctx.fill()
    }
  }
}

function restart() {
  const { n, alpha } = props.params
  city?.free()
  city = new City(n, alpha, props.still ? 1 : 1 + Math.floor(Math.random() * 1e9))
  pts = city.points()
  edges = city.edges()
  radius = city.radius()
  paths = JSON.parse(city.paths(BUDGET))
  total = SETTLE + BUILD + STEP * Math.max(0, ...paths.map((p) => p.length - 1))
  t = reducedMotion() || props.still ? total : 0
  report()
  if (done()) {
    stop()
    return paint()
  }
  start((dt) => {
    if (props.running) t = Math.min(total, t + dt)
    paint()
    if (done()) report()
    return !done()
  })
}

onMounted(restart)
onBeforeUnmount(() => city?.free())
watchRestart(props, restart)
watch(() => props.ui, () => city && report())
</script>

<template>
  <div ref="box" class="relative h-full w-full">
    <canvas ref="canvas" role="img" :aria-label="ui.models.city" class="absolute inset-0 h-full w-full" />
  </div>
</template>
