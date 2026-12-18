<script setup>
// The closing chapter: four scaling laws, each with what the data show and the report that measures it.
import { paragraphs, rich, siteHref } from '../content.js'

defineProps({ laws: Array, ui: Object })
</script>

<template>
  <ol class="mt-8 flex flex-col">
    <li v-for="(law, i) in laws" :id="`law-${i + 1}`" :key="i" class="grid scroll-mt-4 grid-cols-[2.5rem_1fr] border-t border-hair py-6 first:border-ink">
      <span class="tnum text-h3 font-light" aria-hidden="true">{{ i + 1 }}</span>
      <article>
        <h3 class="text-lead font-semibold leading-snug tracking-tight">{{ law.short }}</h3>
        <div class="mt-2 flex flex-col gap-3 text-body">
          <p v-for="(p, j) in paragraphs(law.says)" :key="j" v-html="rich(p)" />
          <div v-html="rich(law.formula)" />
        </div>
        <p class="mt-2 text-ui font-medium">
          <a :href="siteHref(law.report)" class="ix inline-flex h-11 items-center underline decoration-hair underline-offset-4 hover:decoration-ink">{{ ui.report }} ›</a>
        </p>
        <p class="mt-2 text-note text-muted">{{ ui.source }}: {{ law.source }}</p>
      </article>
    </li>
  </ol>
</template>
