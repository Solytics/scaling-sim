// Pure helpers of the model views: colours from the CSS tokens, scales, the tree's level layout,
// slider clamping. Model numbers come from the Rust core; these only place things on screen.

const TOKENS = ['paper', 'surface', 'ink', 'ink2', 'muted', 'faint', 'hair', 'node', 'link', 'accent']

/** The design tokens the canvas and Plot need, read from CSS (`@theme static`). */
export function palette() {
  const css = getComputedStyle(document.documentElement)
  return Object.fromEntries(TOKENS.map((k) => [k, css.getPropertyValue(`--color-${k}`).trim()]))
}

export const reducedMotion = () => matchMedia('(prefers-reduced-motion: reduce)').matches

/** Linear map from domain [d0, d1] to range [r0, r1]. */
export const linear = ([d0, d1], [r0, r1]) => (v) => r0 + ((v - d0) / (d1 - d0)) * (r1 - r0)

/** Log map, clamped to the domain: zero, negative or non-finite masses (dead firms) stay on screen. */
export function logScale([d0, d1], range) {
  const [l0, l1] = [Math.log(d0), Math.log(d1)]
  const lin = linear([l0, l1], range)
  return (m) => {
    const l = m > 0 ? Math.log(m) : -Infinity
    return lin(Number.isNaN(l) ? l0 : Math.min(Math.max(l, l0), l1))
  }
}

/** Beyond this many vessels a level is drawn as one band: they would merge into it anyway. */
export const MAX_SEGMENTS = 4096

/**
 * The branching tree in the unit square, aorta at the top: level k holds nᵏ segments, each from
 * its parent's end to the middle of its own slot. Vessels get shorter by n^(−1/3) per level
 * (WBE's space filling), so the levels' heights shrink and sum to 1.
 * Returns [{count, y0, y1, segments: [{x0, y0, x1, y1}] | null}] for k = 0..levels.
 */
export function treeLayout(n, levels) {
  const lengths = Array.from({ length: levels + 1 }, (_, k) => n ** (-k / 3))
  const total = lengths.reduce((a, b) => a + b, 0)
  const out = []
  let y0 = 0
  for (let k = 0; k <= levels; k++) {
    const count = n ** k
    const y1 = k === levels ? 1 : y0 + lengths[k] / total
    const parent = out[k - 1]?.segments
    const segments =
      count > MAX_SEGMENTS || (k > 0 && !parent)
        ? null
        : Array.from({ length: count }, (_, j) => {
            const x1 = (j + 0.5) / count
            const p = parent?.[Math.floor(j / n)]
            return { x0: p ? p.x1 : x1, y0, x1, y1 }
          })
    out.push({ count, y0, y1, segments })
    y0 = y1
  }
  return out
}

const decimals = (step) => (String(step).split('.')[1] ?? '').length

/** A slider value inside its explore.toml range and on its step; wasm traps outside the ranges. */
export function clampSlider(s, v) {
  const x = Number(v)
  if (!Number.isFinite(x)) return s.value
  const snapped = s.min + Math.round((Math.min(Math.max(x, s.min), s.max) - s.min) / s.step) * s.step
  return Number(Math.min(snapped, s.max).toFixed(decimals(s.step)))
}

/**
 * Time shown for the growth curve dm/dt = m^b − c·m: below b = 1 six relaxation times 1/(c(1−b)),
 * enough to reach the plateau; from b = 1 on the curve ends at its mass cap long before.
 */
// c of a growth view: chapters set it (b > 1 runs with c = 0, like the report); sliders keep 0.1
export const growthUpkeep = (params) => params.c ?? 0.1

export const growthSpan = (b, c = 0.1) => (b < 1 ? 6 / (c * (1 - b)) : 1000)

/**
 * Ticks for a log axis from `lo` to at least `hi`: powers of ten, the top rounded up so the
 * largest value sits below a labelled tick; at most six ticks (every k-th decade if needed).
 */
export function decades(lo, hi) {
  const top = Math.max(1, Math.ceil(Math.log10(hi / lo) - 1e-9))
  const step = Math.ceil(top / 5)
  return Array.from({ length: Math.ceil(top / step) + 1 }, (_, i) => lo * 10 ** (i * step))
}
