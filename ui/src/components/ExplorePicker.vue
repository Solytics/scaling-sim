<script setup>
// Explore: pick the model (4 chips), then turn its sliders (explore.<lang>.toml); every change
// restarts the view.
import { MODEL_IDS } from '../content.js'

const props = defineProps({ ui: Object, model: String, sliders: Array, values: Object })
const emit = defineEmits(['model', 'set'])
const chip = (on) => (on ? 'border-ink bg-ink text-paper' : 'border-hair hover:border-ink hover:bg-surface')
const show = (s) => new Intl.NumberFormat(props.ui.locale, { maximumFractionDigits: (String(s.step).split('.')[1] ?? '').length }).format(props.values[s.key])
</script>

<template>
  <div class="flex flex-col gap-6">
    <fieldset>
      <legend class="caps text-note font-semibold">{{ ui.model }}</legend>
      <div class="mt-3 flex flex-wrap gap-2">
        <button
          v-for="m in MODEL_IDS"
          :key="m"
          class="ix h-11 border px-3 text-note font-medium lg:px-4 lg:text-ui"
          :class="chip(model === m)"
          :aria-pressed="model === m"
          @click="emit('model', m)"
        >
          {{ ui.models[m] }}
        </button>
      </div>
    </fieldset>
    <fieldset>
      <legend class="caps text-note font-semibold">{{ ui.sliders }}</legend>
      <div v-for="s in sliders" :key="`${model}-${s.key}`" class="mt-4">
        <label :for="`slider-${s.key}`" class="flex items-baseline justify-between gap-4 text-ui font-medium">
          {{ s.label }}
          <span class="tnum font-semibold">{{ show(s) }}</span>
        </label>
        <input
          :id="`slider-${s.key}`"
          type="range"
          class="ix mt-1 h-11 w-full cursor-pointer accent-ink"
          :min="s.min"
          :max="s.max"
          :step="s.step"
          :value="values[s.key]"
          :aria-describedby="`slider-${s.key}-help`"
          @input="(e) => emit('set', s.key, e.target.value)"
        />
        <p :id="`slider-${s.key}-help`" class="text-note text-muted">{{ s.help }}</p>
      </div>
    </fieldset>
  </div>
</template>
