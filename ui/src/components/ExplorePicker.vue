<script setup>
// Explore: pick the model (4 chips). Task 6 adds its sliders from explore.<lang>.toml.
import { MODEL_IDS } from '../content.js'

defineProps({ ui: Object, model: String })
const emit = defineEmits(['model'])
const chip = (on) => (on ? 'border-ink bg-ink text-paper' : 'border-hair hover:border-ink hover:bg-surface')
</script>

<template>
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
</template>
