import { watch } from 'vue'

// Calls `restart` when the params change in value or the run counter bumps. The sources are
// separate, so a language switch (a new but equal params object) does not restart a running view.
export function watchRestart(props, restart, options) {
  watch([() => JSON.stringify(props.params), () => props.run], restart, options)
}
