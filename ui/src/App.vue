<script setup>
// Tour (six chapters) or Explore (one model per page). The URL path names language and state
// (/en/tour/4/, /de/explore/city/); the model view sits left, the text card right.
import { computed, nextTick, onBeforeUnmount, onMounted, reactive, ref, watch, watchEffect } from 'vue'
import { LANGS, MODEL_IDS, VIEW_MODEL, loadTexts } from './content.js'
import { parseUrl, toPath } from './lib/route.js'
import { pageTitle } from './lib/site.js'
import { clampSlider } from './lib/views.js'
import { usePersisted } from './composables/usePersisted.js'
import AppHeader from './components/AppHeader.vue'
import ModelView from './components/ModelView.vue'
import TourCard from './components/TourCard.vue'
import ExploreCard from './components/ExploreCard.vue'
import TourNav from './components/TourNav.vue'
import LegalLinks from './components/LegalLinks.vue'

const TEXTS = loadTexts()
const MODES = ['tour', 'explore']
const TOTAL = TEXTS.en.story.length
const OPTS = { chapters: TOTAL, laws: TEXTS.en.laws.length, models: MODEL_IDS, langs: LANGS }

const lang = usePersisted('lang', navigator.language.startsWith('de') ? 'de' : 'en', (l) => LANGS.includes(l))
const mode = usePersisted('mode', 'tour', (m) => MODES.includes(m))
const texts = computed(() => TEXTS[lang.value])
const ui = computed(() => texts.value.ui)

// --- route ---
const FALLBACK = { tour: { mode: 'tour', chapter: 1 }, explore: { mode: 'explore', model: MODEL_IDS[0] } }
// the path's language wins over the stored one; `/` and bare paths get the full path
const route = ref(null)
function writeUrl(push) {
  const target = toPath(lang.value, route.value)
  if (location.pathname + location.hash !== target) history[push ? 'pushState' : 'replaceState'](null, '', target)
}
function readUrl() {
  const u = parseUrl(location.pathname, location.hash, OPTS)
  if (u.lang) lang.value = u.lang
  route.value = u.route ?? FALLBACK[mode.value]
  writeUrl(false)
}
readUrl()
const go = (r) => {
  route.value = r
  writeUrl(true)
}
const switchLang = () => {
  lang.value = lang.value === 'de' ? 'en' : 'de'
  writeUrl(true)
}
const last = { ...FALLBACK }
watch(route, (r) => {
  mode.value = r.mode
  last[r.mode] = r
}, { immediate: true })

const tour = computed(() => route.value.mode === 'tour')
const chapter = computed(() => (tour.value ? texts.value.story[route.value.chapter - 1] : null))
const MODEL_VIEW = Object.fromEntries(Object.entries(VIEW_MODEL).map(([v, m]) => [m, v]))
const view = computed(() => (tour.value ? chapter.value.view : MODEL_VIEW[route.value.model]))
// explore: each model's slider values, from the explore.toml defaults; kept while switching models
const DEFAULTS = Object.fromEntries(MODEL_IDS.map((m) => [m, Object.fromEntries(TEXTS.en.explore[m].slider.map((s) => [s.key, s.value]))]))
const sliders = reactive(structuredClone(DEFAULTS))
const params = computed(() => (tour.value ? chapter.value.params : sliders[route.value.model]))
function setSlider(key, v) {
  const m = route.value.model
  sliders[m][key] = clampSlider(texts.value.explore[m].slider.find((s) => s.key === key), v)
}

const switchMode = (m) => m !== route.value.mode && go(last[m])
const toChapter = (c) => go({ mode: 'tour', chapter: Math.min(Math.max(c, 1), TOTAL) })
function next() {
  if (route.value.chapter === TOTAL) switchMode('explore')
  else toChapter(route.value.chapter + 1)
}

// --- scrolling and keys ---
const scroller = ref(null)
const cardScroll = ref(null)
const card = ref(null)
// a law in the URL (/en/tour/6/#law-2) scrolls to it, else the card starts at its top
async function place() {
  await nextTick()
  const law = route.value.law && document.getElementById(`law-${route.value.law}`)
  if (law) return law.scrollIntoView({ block: 'start' })
  // phone: card top just under the sticky view; desktop: the card column's own scroll
  const top = card.value?.offsetTop - (scroller.value?.firstElementChild?.offsetHeight ?? 0)
  if (scroller.value && scroller.value.scrollTop > top) scroller.value.scrollTop = Math.max(top, 0)
  if (cardScroll.value) cardScroll.value.scrollTop = 0
}
watch(route, place)
function onKey(e) {
  if (!tour.value || e.altKey || e.ctrlKey || e.metaKey || /INPUT|TEXTAREA|SELECT/.test(e.target.tagName)) return
  if (e.key === 'ArrowRight' && route.value.chapter < TOTAL) toChapter(route.value.chapter + 1)
  if (e.key === 'ArrowLeft') toChapter(route.value.chapter - 1)
}
onMounted(() => {
  place()
  addEventListener('popstate', readUrl)
  addEventListener('keydown', onKey)
})
onBeforeUnmount(() => {
  removeEventListener('popstate', readUrl)
  removeEventListener('keydown', onKey)
})
watchEffect(() => {
  document.documentElement.lang = lang.value
  document.title = pageTitle(texts.value, route.value)
})
</script>

<template>
  <div class="flex h-dvh flex-col overflow-x-clip">
    <button class="ix sr-only z-50 bg-ink px-4 py-2 text-paper focus:not-sr-only focus:absolute focus:left-2 focus:top-2" @click="card.focus()">
      {{ ui.skip }}
    </button>
    <AppHeader :ui="ui" :lang="lang" :mode="route.mode" @mode="switchMode" @lang="switchLang" />

    <main ref="scroller" class="scroll-quiet relative min-h-0 flex-1 overflow-y-auto overflow-x-clip wide:flex wide:overflow-hidden">
      <section class="sticky top-0 z-10 flex h-[42svh] flex-col border-b border-hair bg-paper md:h-[45svh] wide:static wide:h-auto wide:min-w-0 wide:flex-1 wide:border-b-0">
        <div class="min-h-0 flex-1">
          <ModelView :view="view" :params="params" :ui="ui" :lang="lang" :defaults="DEFAULTS" />
        </div>
      </section>

      <aside class="wide:flex wide:w-(--card-w) wide:shrink-0 wide:flex-col wide:border-l wide:border-hair">
        <div ref="cardScroll" class="scroll-quiet wide:min-h-0 wide:flex-1 wide:overflow-y-auto">
          <article ref="card" tabindex="-1" class="mx-auto box-content max-w-prose px-6 pb-12 pt-8 outline-none wide:max-w-none lg:px-10 lg:pt-10">
            <TourCard
              v-if="tour"
              :ui="ui"
              :lang="lang"
              :laws="texts.laws"
              :chapter="chapter"
              :n="route.chapter"
              :total="TOTAL"
              @explore="(m) => go({ mode: 'explore', model: m })"
            />
            <ExploreCard
              v-else
              :ui="ui"
              :lang="lang"
              :explore="texts.explore"
              :model="route.model"
              :values="sliders[route.model]"
              @model="(m) => go({ mode: 'explore', model: m })"
              @set="setSlider"
              @tour="switchMode('tour')"
            />
          </article>
          <LegalLinks :ui="ui" class="mx-auto box-content max-w-prose px-6 pb-8 wide:max-w-none lg:px-10" />
        </div>
        <TourNav v-if="tour" :ui="ui" :chapter="route.chapter" :total="TOTAL" :nudge="false" @back="toChapter(route.chapter - 1)" @next="next" />
      </aside>
    </main>
  </div>
</template>
