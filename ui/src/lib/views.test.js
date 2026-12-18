// Pure helpers of the model views: scales, the tree's level layout, slider clamping.
import { expect, test } from 'vitest'
import { MAX_SEGMENTS, growthUpkeep, clampSlider, decades, growthSpan, linear, logScale, treeLayout } from './views.js'

test('tree_layout_counts', () => {
  for (const [n, levels] of [[2, 8], [3, 4], [4, 5]]) {
    const L = treeLayout(n, levels)
    expect(L).toHaveLength(levels + 1)
    L.forEach((level, k) => {
      expect(level.count).toBe(n ** k)
      expect(level.segments).toHaveLength(n ** k)
    })
  }
})

test('tree layout: children hang below their parent, inside the unit square', () => {
  const L = treeLayout(2, 3)
  for (let k = 1; k < L.length; k++) {
    L[k].segments.forEach((s, j) => {
      const parent = L[k - 1].segments[Math.floor(j / 2)]
      expect([s.x0, s.y0]).toEqual([parent.x1, parent.y1])
      for (const v of [s.x0, s.y0, s.x1, s.y1]) expect(v >= 0 && v <= 1).toBe(true)
      expect(s.y1).toBeGreaterThan(s.y0)
    })
  }
  expect(L.at(-1).segments[0].y1).toBeCloseTo(1)
})

test('levels too dense to draw one by one keep their count but no segments', () => {
  const L = treeLayout(4, 12)
  expect(L[12].count).toBe(4 ** 12)
  expect(L[12].segments).toBeNull()
  expect(L.filter((l) => l.segments).every((l) => l.count <= MAX_SEGMENTS)).toBe(true)
})

test('log_scale_is_finite_for_dead_firms', () => {
  const y = logScale([0.1, 30], [200, 0])
  for (const m of [0, -1, NaN, Infinity, 1e-300, 1e300]) expect(Number.isFinite(y(m)), String(m)).toBe(true)
  expect(y(0.1)).toBe(200)
  expect(y(30)).toBe(0)
  expect(y(0)).toBe(200) // below the domain: on the bottom edge
  expect(y(1)).toBeGreaterThan(0)
  expect(y(1)).toBeLessThan(200)
})

test('linear scale maps the domain onto the range', () => {
  const x = linear([0, 150], [10, 310])
  expect(x(0)).toBe(10)
  expect(x(75)).toBe(160)
  expect(x(150)).toBe(310)
})

test('slider values stay inside the explore range and on its step', () => {
  const s = { min: 2, max: 4, step: 1, value: 2 }
  expect(clampSlider(s, 0)).toBe(2)
  expect(clampSlider(s, 9)).toBe(4)
  expect(clampSlider(s, '3')).toBe(3)
  expect(clampSlider(s, NaN)).toBe(2)
  const b = { min: 0.6, max: 1, step: 0.05, value: 0.75 }
  expect(clampSlider(b, 0.6 + 8 * 0.05)).toBe(1) // exactly 1: the firm model switches a at b = 1
  expect(clampSlider(b, '0.7500000001')).toBe(0.75)
})

test('growth span: long enough to reach the plateau below b = 1, open above', () => {
  expect(growthSpan(0.75)).toBeGreaterThan(200)
  expect(growthSpan(0.5)).toBeLessThan(growthSpan(0.75))
  expect(growthSpan(1)).toBeGreaterThan(100)
  expect(Number.isFinite(growthSpan(1.25))).toBe(true)
})

test('log axis decades: the top tick reaches the curve\'s maximum, at most six ticks', () => {
  expect(decades(1, 9500)).toEqual([1, 10, 100, 1000, 10000])
  expect(decades(1, 1e4)).toEqual([1, 10, 100, 1000, 10000])
  expect(decades(1, 10)).toEqual([1, 10])
  for (const hi of [9500, 1.2e4, 3e7, 1e12, 2e12]) {
    const t = decades(1, hi)
    expect(t.at(-1), String(hi)).toBeGreaterThanOrEqual(hi)
    expect(t.length, String(hi)).toBeLessThanOrEqual(6)
  }
})

test('growth upkeep: the chapter sets c, the explore sliders fall back to 0.1', () => {
  expect(growthUpkeep({ b: 1.25, c: 0 })).toBe(0)
  expect(growthUpkeep({ b: 0.75 })).toBe(0.1)
})
