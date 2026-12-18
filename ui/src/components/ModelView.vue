<script setup>
// The model on the left: one view per `view` (tree, growth, city, firms) with the bar below it
// (pause/play, then watch again; the model facts; the firms' alive counter). The laws chapter
// (`none`) shows all four models at rest, each at its explore defaults.
import { ref, watch } from 'vue'
import { VIEW_MODEL } from '../content.js'
import TreeView from './TreeView.vue'
import GrowthView from './GrowthView.vue'
import CityView from './CityView.vue'
import FirmsView from './FirmsView.vue'

const props = defineProps({ view: String, params: Object, ui: Object, lang: String, defaults: Object })

const VIEWS = { tree: TreeView, growth: GrowthView, city: CityView, firms: FirmsView }
const running = ref(true)
const run = ref(0) // bumped by "watch again": the view restarts with new luck
const state = ref({ facts: '', done: false, count: null })

watch(() => [props.view, JSON.stringify(props.params)], () => (running.value = true))
const again = () => {
  running.value = true
  run.value++
}
</script>

<template>
  <div v-if="view === 'none'" class="grid h-full grid-cols-2 grid-rows-2 gap-px bg-hair">
    <div v-for="(model, v) in VIEW_MODEL" :key="v" class="min-h-0 min-w-0 bg-paper p-2">
      <component :is="VIEWS[v]" :params="defaults[model]" :ui="ui" :lang="lang" :running="false" :run="0" still />
    </div>
  </div>
  <div v-else class="flex h-full flex-col">
    <div class="min-h-0 flex-1">
      <component :is="VIEWS[view]" :key="view" :params="params" :ui="ui" :lang="lang" :running="running" :run="run" @state="(s) => (state = s)" />
    </div>
    <div class="flex h-12 shrink-0 items-center gap-4 pl-1 pr-4 wide:border-t wide:border-hair lg:h-24 lg:gap-6 lg:px-8">
      <button
        v-if="state.done"
        class="ix inline-flex h-11 shrink-0 items-center gap-2 whitespace-nowrap px-3 text-ui font-medium hover:bg-surface lg:border lg:border-hair lg:px-4 lg:hover:border-ink"
        :title="ui.againHint"
        @click="again"
      >
        <span aria-hidden="true">↻</span><span class="hidden sm:inline">{{ ui.again }}</span>
      </button>
      <button
        v-else
        class="ix inline-flex h-11 min-w-11 shrink-0 items-center gap-2 px-3 text-ui font-medium hover:bg-surface lg:border lg:border-hair lg:px-4 lg:hover:border-ink"
        :aria-label="running ? ui.pause : ui.play"
        @click="running = !running"
      >
        <svg v-if="running" width="12" height="14" viewBox="0 0 12 14" aria-hidden="true"><path d="M1 0h3v14H1zM8 0h3v14H8z" fill="currentColor" /></svg>
        <svg v-else width="12" height="14" viewBox="0 0 12 14" aria-hidden="true"><path d="M0 0l12 7-12 7z" fill="currentColor" /></svg>
        <span class="hidden lg:inline">{{ running ? ui.pause : ui.play }}</span>
      </button>
      <p class="tnum line-clamp-2 min-w-0 flex-1 text-tick text-ink2 lg:text-note">{{ state.facts }}</p>
      <p v-if="view === 'firms' && state.count != null" class="tnum flex shrink-0 items-baseline gap-1 text-ui text-muted lg:gap-2">
        <span class="font-semibold text-ink lg:text-n39 lg:font-light lg:tracking-tight">{{ state.count }}</span>
        {{ ui.alive }}
      </p>
    </div>
  </div>
</template>
