<script setup>
// WBE supply network: level k drawn as nᵏ vessels, revealed level by level from the aorta down.
// Vessels thin by n^(−1/2) per level (area-preserving); the newest level is the accent.
import { onMounted, watch } from 'vue'
import { tree } from '../wasm/webcore.js'
import { fill } from '../content.js'
import { palette, reducedMotion, treeLayout } from '../lib/views.js'
import { useCanvas } from '../composables/useCanvas.js'
import { watchRestart } from '../composables/watchRestart.js'
import { useRun } from '../composables/useRun.js'

const props = defineProps({ params: Object, ui: Object, running: Boolean, run: Number, still: Boolean })
const emit = defineEmits(['state'])

const PER_LEVEL = 0.4 // seconds per level
const color = palette()
const { box, canvas, surface } = useCanvas(paint)
const { start, stop } = useRun()

let layout = []
let info = null
let shown = 0 // levels revealed, fractional while one grows

const done = () => shown >= layout.length

function report() {
  const num = (x, d) => new Intl.NumberFormat(props.ui.locale, { maximumFractionDigits: d }).format(x)
  const facts = { levels: props.params.levels, capillaries: num(info.capillaries, 0), exponent: num(info.exponent, 3) }
  emit('state', { facts: fill(props.ui.treeFacts, facts), done: done() })
}

function paint() {
  const s = surface()
  if (!s || !layout.length) return
  const { ctx, w, h } = s
  const pad = Math.max(12, Math.min(w, h) * 0.05)
  const X = (x) => pad + x * (w - 2 * pad)
  const Y = (y) => pad + y * (h - 2 * pad)
  const n = props.params.branching
  const base = Math.max(2, Math.min(w, h) / 45)
  ctx.lineCap = 'round'
  layout.forEach((level, k) => {
    if (k >= shown) return
    const growing = !done() && k === Math.floor(shown)
    ctx.globalAlpha = growing ? Math.min(1, 0.25 + (shown - k)) : 1
    const c = growing ? color.accent : color.node
    if (!level.segments) {
      ctx.fillStyle = c
      ctx.globalAlpha *= 0.55
      ctx.fillRect(X(0), Y(level.y0), w - 2 * pad, Math.max(1, Y(level.y1) - Y(level.y0)))
      return
    }
    ctx.strokeStyle = c
    ctx.lineWidth = Math.max(0.5, base * n ** (-k / 2))
    ctx.beginPath()
    for (const g of level.segments) {
      ctx.moveTo(X(g.x0), Y(g.y0))
      ctx.lineTo(X(g.x1), Y(g.y1))
    }
    ctx.stroke()
  })
  ctx.globalAlpha = 1
}

function restart() {
  const { branching, levels } = props.params
  info = JSON.parse(tree(branching, levels))
  layout = treeLayout(branching, levels)
  shown = reducedMotion() || props.still ? layout.length : 0
  report()
  if (done()) {
    stop()
    return paint()
  }
  start((dt) => {
    if (props.running) shown = Math.min(layout.length, shown + dt / PER_LEVEL)
    paint()
    if (done()) report()
    return !done()
  })
}

onMounted(restart)
watchRestart(props, restart)
watch(() => props.ui, () => info && report())
</script>

<template>
  <div ref="box" class="relative h-full w-full">
    <canvas ref="canvas" role="img" :aria-label="ui.models.organism" class="absolute inset-0 h-full w-full" />
  </div>
</template>
