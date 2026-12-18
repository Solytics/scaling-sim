import { ref, watch } from 'vue'

/** A ref kept in localStorage as JSON; `valid` guards against stale or foreign values. */
export function usePersisted(key, fallback, valid = () => true) {
  let saved
  try {
    saved = JSON.parse(localStorage.getItem(key))
  } catch {
    saved = null
  }
  const value = ref(saved !== null && valid(saved) ? saved : fallback)
  watch(value, (v) => {
    try {
      localStorage.setItem(key, JSON.stringify(v))
    } catch {
      // storage blocked or full: the choice holds for this visit only
    }
  })
  return value
}
