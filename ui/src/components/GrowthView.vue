<script setup>
// Growth dm/dt = a·m^b − c·m from the Rust core, drawn over model time on a log mass axis. For
// `cycles` the bars below show each tenfold cycle's duration (b > 1: each shorter than the last);
// a bar appears once the curve has grown by its factor.
import { onBeforeUnmount, onMounted, ref, watch } from 'vue'
import * as Plot from '@observablehq/plot'
import { cycles, grow } from '../wasm/webcore.js'
import { decades, growthSpan, growthUpkeep, palette, reducedMotion } from '../lib/views.js'
import { watchRestart } from '../composables/watchRestart.js'
import { useRun } from '../composables/useRun.js'

const props = defineProps({ params: Object, ui: Object, running: Boolean, run: Number, still: Boolean })
const emit = defineEmits(['state'])

// the growth report's run: a = 1, m0 = 1; c = 0.1 below b = 1, 0 for the b = 1.25 chapter (params.c); the curve stops at the mass cap
const [A, M0, M_CAP, POINTS] = [1, 1, 1e12, 400]
const FACTOR = 10
const COUNT = 8
const SECONDS = 5

const color = palette()
const el = ref(null)
const curveEl = ref(null)
const barsEl = ref(null)
const { start, stop } = useRun()

let pts = []
let cyc = null
let tEnd = 1
let mMax = FACTOR
let progress = 0

const done = () => progress >= 1
const report = () => emit('state', { facts: cyc ? props.ui.cyclesFacts : '', done: done() })

function render() {
  if (!curveEl.value || !pts.length) return
  const num = new Intl.NumberFormat(props.ui.locale, { notation: 'compact', maximumSignificantDigits: 2 }).format
  const t = progress * tEnd
  const shown = pts.filter((p) => p[0] <= t)
  const head = shown.at(-1)
  const ticks = decades(M0, mMax)
  const style = { fontSize: '12px', fontFamily: 'inherit', background: 'transparent' }
  const width = el.value.clientWidth
  const height = curveEl.value.clientHeight
  curveEl.value.replaceChildren(
    Plot.plot({
      width,
      height,
      marginLeft: 52,
      marginBottom: 36,
      marginRight: 20,
      style,
      x: { domain: [0, tEnd], label: props.ui.time, labelAnchor: 'right', labelArrow: 'none', tickFormat: num, ticks: 5 },
      y: { type: 'log', domain: [M0, ticks.at(-1)], label: props.ui.mass, labelArrow: 'none', grid: true, tickFormat: num, ticks },
      marks: [
        Plot.line(shown, { x: (d) => d[0], y: (d) => d[1], stroke: color.node, strokeWidth: 2.5 }),
        Plot.dot(head ? [head] : [], { x: (d) => d[0], y: (d) => d[1], r: 4, fill: color.accent }),
      ],
    }),
  )
  if (!cyc || !barsEl.value) return
  const reached = cyc.filter((_, i) => head && head[1] >= M0 * FACTOR ** (i + 1))
  barsEl.value.replaceChildren(
    Plot.plot({
      width,
      height: barsEl.value.clientHeight,
      marginLeft: 52,
      marginBottom: 36,
      marginRight: 20,
      style,
      x: { type: 'band', domain: cyc.map((_, i) => i + 1), label: props.ui.cycle, labelAnchor: 'right', labelArrow: 'none' },
      color: { type: 'identity' },
      y: { domain: [0, Math.max(...cyc.map((c) => c.duration))], label: props.ui.duration, labelArrow: 'none', grid: true, tickFormat: num, ticks: 3 },
      marks: [
        Plot.barY(reached, { x: (_, i) => i + 1, y: 'duration', fill: (_, i) => (i === reached.length - 1 && !done() ? color.accent : color.node) }),
        Plot.ruleY([0], { stroke: color.hair }),
      ],
    }),
  )
}

function restart() {
  const b = props.params.b
  const c = growthUpkeep(props.params)
  const flat = grow(A, b, c, M0, growthSpan(b, c), M_CAP, POINTS)
  pts = []
  for (let i = 0; i < flat.length; i += 2) pts.push([flat[i], flat[i + 1]])
  tEnd = pts.at(-1)[0]
  mMax = Math.max(FACTOR, ...pts.map((p) => p[1]))
  cyc = props.params.cycles ? JSON.parse(cycles(b, FACTOR, COUNT)) : null
  progress = reducedMotion() || props.still ? 1 : 0
  report()
  if (done()) {
    stop()
    return render()
  }
  start((dt) => {
    const before = progress
    if (props.running) progress = Math.min(1, progress + dt / SECONDS)
    if (progress !== before) render() // a paused view keeps its charts
    if (done()) report()
    return !done()
  })
}

let resize
onMounted(() => {
  restart()
  resize = new ResizeObserver(render)
  resize.observe(el.value)
})
onBeforeUnmount(() => resize?.disconnect())
watchRestart(props, restart, { flush: 'post' })
watch(() => props.ui, () => {
  report()
  render()
})
</script>

<template>
  <div ref="el" class="tnum flex h-full w-full flex-col overflow-hidden text-ink2" role="img" :aria-label="ui.models.growth">
    <div ref="curveEl" class="min-h-0 flex-1" />
    <div v-if="params.cycles" ref="barsEl" class="h-[38%] shrink-0" />
  </div>
</template>
