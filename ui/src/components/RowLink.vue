<script setup>
// A full-width row between hairlines that leads somewhere: a link with href, else a button.
defineProps({ href: String })
</script>

<template>
  <component
    :is="href ? 'a' : 'button'"
    :href="href"
    :target="href ? '_blank' : undefined"
    :rel="href ? 'noopener' : undefined"
    class="ix group -mx-2 flex h-12 items-center justify-between border-t border-hair px-2 text-left text-ui font-medium hover:bg-surface"
  >
    <span class="underline decoration-hair decoration-1 underline-offset-4 group-hover:decoration-ink"><slot /></span>
    <span aria-hidden="true">›</span>
  </component>
</template>
