// One requestAnimationFrame loop per view: a restart cancels the old loop before the new one runs.
import { afterEach, beforeEach, expect, test } from 'vitest'
import { useRun } from './useRun.js'

let pending // frame id -> callback
let nextId
let cancelled
beforeEach(() => {
  pending = new Map()
  nextId = 1
  cancelled = []
  globalThis.requestAnimationFrame = (cb) => {
    pending.set(nextId, cb)
    return nextId++
  }
  globalThis.cancelAnimationFrame = (id) => {
    cancelled.push(id)
    pending.delete(id)
  }
})
afterEach(() => {
  delete globalThis.requestAnimationFrame
  delete globalThis.cancelAnimationFrame
})

/** Runs every pending frame once at time `now` (ms). */
function flush(now) {
  const due = [...pending]
  pending.clear()
  for (const [, cb] of due) cb(now)
}

test('start_cancels_previous', () => {
  const run = useRun()
  const calls = []
  run.start(() => calls.push('old'))
  const first = [...pending.keys()][0]
  run.start(() => calls.push('new'))
  expect(cancelled).toEqual([first])
  expect(pending.size).toBe(1)
  flush(0)
  flush(16)
  expect(calls).toEqual(['new', 'new'])
  expect(pending.size).toBe(1)
})

test('dt is in seconds, 0 on the first frame and capped at 0.1 s', () => {
  const run = useRun()
  const dts = []
  run.start((dt) => dts.push(dt))
  flush(1000)
  flush(1016)
  flush(5000) // a hidden tab: no burst
  expect(dts[0]).toBe(0)
  expect(dts[1]).toBeCloseTo(0.016)
  expect(dts[2]).toBe(0.1)
})

test('a frame returning false ends the loop; stop cancels it', () => {
  const run = useRun()
  run.start(() => false)
  flush(0)
  expect(pending.size).toBe(0)
  run.start(() => {})
  run.stop()
  expect(pending.size).toBe(0)
})
