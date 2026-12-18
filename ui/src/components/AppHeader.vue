<script setup>
// Title, Tour/Explore, the other language, a link to volume 1. One row, never wraps.
import { volume1Href } from '../content.js'

const MODES = ['tour', 'explore']

defineProps({ ui: Object, lang: String, mode: String })
const emit = defineEmits(['mode', 'lang'])
const seg = (on) => (on ? 'bg-ink text-paper' : 'hover:bg-surface')
</script>

<template>
  <header class="flex h-12 shrink-0 items-center justify-between gap-2 border-b border-hair pl-4 lg:h-14 lg:px-8">
    <div class="flex min-w-0 items-baseline gap-4">
      <h1 class="truncate text-ui font-semibold tracking-tight lg:text-lead lg:tracking-head">{{ ui.title }}</h1>
      <a
        :href="volume1Href(ui, lang)"
        class="ix hidden truncate text-note text-muted underline decoration-hair underline-offset-4 hover:text-ink hover:decoration-ink md:inline"
      >
        {{ ui.volume1 }}
      </a>
    </div>
    <div class="flex shrink-0 items-center lg:gap-4">
      <div role="group" :aria-label="ui.mode" class="flex border border-ink">
        <button v-for="m in MODES" :key="m" class="ix h-11 px-3 text-ui font-medium lg:px-4" :class="seg(mode === m)" :aria-pressed="mode === m" @click="emit('mode', m)">
          {{ ui[m] }}
        </button>
      </div>
      <button class="ix h-11 w-11 text-note font-semibold tracking-label hover:bg-surface" :aria-label="ui.langSwitch" @click="emit('lang')">
        {{ ui.langOther }}
      </button>
    </div>
  </header>
</template>
