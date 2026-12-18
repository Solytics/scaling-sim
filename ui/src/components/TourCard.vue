<script setup>
// One tour chapter: number, title, where to look, the takeaway; the last chapter shows the four laws.
import { computed } from 'vue'
import { MODEL_IDS, MODEL_REPORT, VIEW_MODEL, volume1Href } from '../content.js'
import { reportHref } from '../lib/site.js'
import LawCards from './LawCards.vue'
import RowLink from './RowLink.vue'

const props = defineProps({ ui: Object, lang: String, laws: Array, chapter: Object, n: Number, total: Number })
const emit = defineEmits(['explore'])
const model = computed(() => VIEW_MODEL[props.chapter.view])
</script>

<template>
  <div>
    <p class="tnum text-note font-medium tracking-label text-muted">{{ n }} / {{ total }}</p>
    <h2 class="mt-2 text-h3 font-semibold tracking-head lg:text-h2">{{ chapter.title }}</h2>
    <p class="mt-4 text-lead text-ink2">{{ chapter.lead }}</p>

    <LawCards v-if="!model" :laws="laws" :ui="ui" />
    <aside class="mt-8 border-t-2 border-ink pt-4">
      <p class="caps text-note font-semibold">{{ ui.forYou }}</p>
      <p class="mt-2 text-takeaway font-medium tracking-tight">{{ chapter.takeaway }}</p>
    </aside>
    <nav class="mt-8 flex flex-col border-b border-hair">
      <template v-if="model">
        <RowLink @click="emit('explore', model)">{{ ui.exploreOwn }}: {{ ui.models[model] }}</RowLink>
        <RowLink :href="reportHref(lang, MODEL_REPORT[model])">{{ ui.report }}</RowLink>
      </template>
      <template v-else>
        <RowLink @click="emit('explore', MODEL_IDS[0])">{{ ui.exploreOwn }}</RowLink>
        <RowLink :href="volume1Href(ui, lang)">{{ ui.volume1 }}</RowLink>
      </template>
    </nav>
    <p class="mt-6 text-note text-muted">{{ ui.source }}: {{ chapter.source }}</p>
  </div>
</template>
