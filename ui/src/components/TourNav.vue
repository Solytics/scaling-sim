<script setup>
// Back, step dots, Next: the bottom bar on the phone (thumb zone), the card's foot on desktop.
defineProps({ ui: Object, chapter: Number, total: Number, nudge: Boolean })
const emit = defineEmits(['back', 'next'])
</script>

<template>
  <nav class="sticky bottom-0 z-20 flex h-16 shrink-0 items-center justify-between gap-2 border-t border-hair bg-paper px-4 wide:static lg:h-20 lg:px-10" :aria-label="ui.tour">
    <button
      class="ix h-11 w-11 shrink-0 border border-hair text-h3 leading-none hover:border-ink hover:bg-surface disabled:text-muted disabled:hover:border-hair disabled:hover:bg-paper"
      :aria-label="ui.back"
      :disabled="chapter === 1"
      @click="emit('back')"
    >
      ‹
    </button>
    <ol class="hidden gap-1.5 xs:flex" :aria-label="ui.chapterOf.replace('{n}', chapter).replace('{total}', total)">
      <li v-for="i in total" :key="i" class="h-2 w-2 rounded-full" :class="i <= chapter ? 'bg-ink' : 'border border-faint'" />
    </ol>
    <button
      class="ix h-12 min-w-34 shrink-0 whitespace-nowrap bg-ink px-6 text-btn font-semibold text-paper hover:bg-press active:bg-ink motion-safe:data-[nudge=true]:animate-nudge"
      :data-nudge="nudge"
      @click="emit('next')"
    >
      {{ chapter === total ? ui.explore : ui.next }} ›
    </button>
  </nav>
</template>
