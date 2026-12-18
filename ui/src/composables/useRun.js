// One requestAnimationFrame loop per view. `start(fn)` cancels the running loop first, so a restart
// (slider moved mid-animation) never leaves two loops alive. `fn(dt, now)` gets seconds since the
// last frame, 0 on the first, capped at 0.1 s (no burst after a hidden tab); returning false ends it.
import { getCurrentScope, onScopeDispose } from 'vue'

const MAX_DT = 0.1

export function useRun() {
  let frame = null

  function stop() {
    if (frame != null) cancelAnimationFrame(frame)
    frame = null
  }

  function start(fn) {
    stop()
    let last = null
    const loop = (now) => {
      const dt = last == null ? 0 : Math.min((now - last) / 1000, MAX_DT)
      last = now
      frame = fn(dt, now) === false ? null : requestAnimationFrame(loop)
    }
    frame = requestAnimationFrame(loop)
  }

  if (getCurrentScope()) onScopeDispose(stop)
  return { start, stop }
}
