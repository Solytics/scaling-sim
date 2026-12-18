<script setup>
// Placeholder for the model views (Task 6 switches on `view`: tree, growth, city, firms, none).
defineProps({ view: String, params: Object })
</script>

<template>
  <div class="h-full w-full bg-surface" :data-view="view" />
</template>
