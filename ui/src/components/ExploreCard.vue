<script setup>
// Explore: the visitor picks a model and turns its sliders; its question, lead and how to read the view.
import { MODEL_REPORT } from '../content.js'
import { reportHref } from '../lib/site.js'
import ExplorePicker from './ExplorePicker.vue'
import RowLink from './RowLink.vue'

defineProps({ ui: Object, lang: String, explore: Object, model: String, values: Object })
const emit = defineEmits(['model', 'tour', 'set'])
</script>

<template>
  <div>
    <ExplorePicker
      :ui="ui"
      :model="model"
      :sliders="explore[model].slider"
      :values="values"
      @model="(m) => emit('model', m)"
      @set="(k, v) => emit('set', k, v)"
    />
    <h2 class="mt-8 text-h3 font-semibold tracking-head lg:text-h2">{{ explore[model].question }}</h2>
    <p class="mt-4 text-lead text-ink2">{{ explore[model].lead }}</p>
    <h3 class="caps mt-8 border-t border-ink pt-4 text-note font-semibold">{{ ui.reading }}</h3>
    <p class="mt-3 text-body">{{ explore[model].reading }}</p>
    <p class="mt-6 text-note text-muted">{{ ui.watchOnly }}</p>
    <nav class="mt-8 flex flex-col border-b border-hair">
      <RowLink :href="reportHref(lang, MODEL_REPORT[model])">{{ ui.reportTitles[MODEL_REPORT[model]] }}</RowLink>
      <RowLink @click="emit('tour')">{{ ui.tour }}</RowLink>
    </nav>
  </div>
</template>
