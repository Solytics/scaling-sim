// All texts come from content/*.toml, embedded in the Rust core and handed over raw by texts(lang).
import katex from 'katex'
import { parse } from 'smol-toml'
import { texts } from './wasm/webcore.js'

export const LANGS = ['de', 'en']
export const MODEL_IDS = ['growth', 'organism', 'city', 'firms']
/** The report that measures each model. */
export const MODEL_REPORT = { growth: 'growth', organism: 'organisms', city: 'cities', firms: 'companies' }
/** The explore model behind each tour view; `none` (the laws chapter) has none. */
export const VIEW_MODEL = { tree: 'organism', growth: 'growth', city: 'city', firms: 'firms' }
/** The operator's imprint and privacy policy (German law: one click from every page). */
export const LEGAL = { imprint: 'https://solytics.de/impressum/', privacy: 'https://solytics.de/datenschutz/' }

/** lang -> {story: [chapter], laws: [law], explore: {model: …}, ui: {…}}; call after the wasm module is initialised. */
export const loadTexts = () =>
  Object.fromEntries(
    LANGS.map((l) => {
      const raw = JSON.parse(texts(l))
      return [l, { story: parse(raw.story).chapter, laws: parse(raw.laws).law, explore: parse(raw.explore), ui: parse(raw.ui) }]
    }),
  )

/** Volume 1's tour in the same language. */
export const volume1Href = (ui, lang) => `${ui.volume1Href}${lang}/tour/1/`

/** Replace each {name} by its live value; TeX between dollars keeps its braces. "11 %" stays on one line. */
export const fill = (template, facts) =>
  template
    .split('$')
    .map((part, i) => (i % 2 ? part : part.replace(/\{(\w+)\}/g, (all, k) => facts[k] ?? all).replace(/ %/g, '\u00a0%')))
    .join('$')

/** Links in the texts are relative to the site root (reports/…); pages live in subdirectories. */
export const siteHref = (p) => (/^(\/|[a-z]+:)/.test(p) ? p : `/${p}`)

/** Paragraphs are separated by blank lines; single line breaks stay (formulas). */
export const paragraphs = (text) => text.trim().split(/\n\s*\n/)

export const escape = (s) =>
  s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&#39;')

/** One line as HTML: prose escaped, $…$ typeset; a line that is only $…$ is a display formula. */
export function richLine(line) {
  const display = /^\$[^$]+\$$/.test(line.trim())
  return line
    .split('$')
    .map((part, i) => (i % 2 ? katex.renderToString(part, { displayMode: display, throwOnError: false }) : escape(part)))
    .join('')
}

/** A paragraph as HTML, one block per line. */
export const rich = (paragraph) =>
  paragraph
    .split('\n')
    .map((line) => `<span class="block">${richLine(line)}</span>`)
    .join('')
