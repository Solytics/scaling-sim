// A canvas that fills its box at device resolution; `paint` runs again whenever the box resizes.
import { onBeforeUnmount, onMounted, ref } from 'vue'

export const FONT = '12px "IBM Plex Sans", system-ui, sans-serif'

export function useCanvas(paint) {
  const box = ref(null)
  const canvas = ref(null)

  /** The cleared 2d context in CSS pixels, or null before mount. */
  function surface() {
    const [c, b] = [canvas.value, box.value]
    if (!c || !b) return null
    const dpr = window.devicePixelRatio || 1
    const [w, h] = [b.clientWidth, b.clientHeight]
    if (c.width !== Math.round(w * dpr) || c.height !== Math.round(h * dpr)) [c.width, c.height] = [Math.round(w * dpr), Math.round(h * dpr)]
    const ctx = c.getContext('2d')
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0)
    ctx.clearRect(0, 0, w, h)
    ctx.font = FONT
    return { ctx, w, h, dpr }
  }

  let resize
  onMounted(() => {
    resize = new ResizeObserver(() => paint())
    resize.observe(box.value)
  })
  onBeforeUnmount(() => resize?.disconnect())
  return { box, canvas, surface }
}
