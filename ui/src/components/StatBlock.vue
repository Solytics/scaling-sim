<script setup>
// The live answer: a big light number, the headline sentence, and the bar for percentages.
defineProps({ hero: Object, headline: String, bar: Number, evenShare: String })
</script>

<template>
  <div class="mt-8 border-t border-ink pt-6">
    <div class="lg:grid lg:grid-cols-[auto_1fr] lg:items-start lg:gap-x-6">
      <p v-if="hero" aria-hidden="true" class="tnum flex items-start font-light">
        <span class="text-n61 tracking-hero lg:text-n76">{{ hero.value }}</span>
        <span v-if="hero.unit" class="mt-1 ml-1 text-h3 lg:text-h2">{{ hero.unit }}</span>
      </p>
      <p class="tnum mt-4 text-lead font-semibold leading-snug tracking-tight lg:mt-0 lg:pt-1">{{ headline }}</p>
    </div>
    <div v-if="bar != null" class="mt-6" aria-hidden="true">
      <div class="relative h-2 bg-track">
        <div class="absolute inset-y-0 left-0 bg-ink transition-[width] duration-300 ease-ui" :style="{ width: `${Math.min(bar, 100)}%` }" />
      </div>
      <div class="tnum relative mt-1 h-4 text-tick text-muted">
        <span v-if="evenShare" class="absolute left-[5%] -translate-x-px border-l border-muted pl-1">{{ evenShare }}</span>
        <span class="absolute right-0">100 %</span>
      </div>
    </div>
  </div>
</template>
