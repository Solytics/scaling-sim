<script setup>
// Imprint and privacy policy of the operator: one click away on every page, quiet at the card's foot.
import { LEGAL } from '../content.js'

defineProps({ ui: Object })
const link = 'ix underline decoration-hair underline-offset-4 hover:text-ink hover:decoration-ink'
</script>

<template>
  <footer class="text-note text-muted">
    <a :href="LEGAL.imprint" :class="link">{{ ui.imprint }}</a>
    <span aria-hidden="true"> · </span>
    <a :href="LEGAL.privacy" :class="link">{{ ui.privacy }}</a>
  </footer>
</template>
