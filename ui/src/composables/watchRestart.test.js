// A tour view restarts when its params change in value or its run counter bumps, never on a fresh but equal object.
import { expect, test } from 'vitest'
import { nextTick, reactive } from 'vue'
import { watchRestart } from './watchRestart.js'

test('equal params in a new object do not restart; changed params and a bumped run do', async () => {
  const props = reactive({ params: { b: 1 }, run: 0 })
  let n = 0
  watchRestart(props, () => n++)
  props.params = { b: 1 }
  await nextTick()
  expect(n).toBe(0)
  props.params = { b: 2 }
  await nextTick()
  expect(n).toBe(1)
  props.run++
  await nextTick()
  expect(n).toBe(2)
})
