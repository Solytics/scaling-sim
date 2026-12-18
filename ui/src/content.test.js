// Both languages complete, every formula typesets: a missing key or a KaTeX error fails here, not on the page.
import { readFileSync } from 'node:fs'
import katex from 'katex'
import { beforeAll, expect, test } from 'vitest'
import { initSync } from './wasm/webcore.js'
import { LANGS, LEGAL, MODEL_IDS, MODEL_REPORT, fill, loadTexts, paragraphs, rich, richLine, siteHref } from './content.js'

let TEXTS
beforeAll(() => {
  initSync({ module: readFileSync(new URL('./wasm/webcore_bg.wasm', import.meta.url)) })
  TEXTS = loadTexts()
})

/** All strings below an object, e.g. every text of one language. */
const strings = (x) => (typeof x === 'string' ? [x] : x && typeof x === 'object' ? Object.values(x).flatMap(strings) : [])
/** Key paths below an object; array items count by index. */
const keys = (o) => Object.entries(o).flatMap(([k, v]) => (v && typeof v === 'object' ? keys(v).map((s) => `${k}.${s}`) : [k]))

test('texts load from the TOML files: story, laws, explore, ui per language', () => {
  for (const lang of LANGS) expect(Object.keys(TEXTS[lang]).sort()).toEqual(['explore', 'laws', 'story', 'ui'])
})

test('every formula typesets', () => {
  for (const lang of LANGS) {
    for (const s of strings(TEXTS[lang])) {
      for (const [i, tex] of s.split('$').entries()) {
        if (i % 2) expect(() => katex.renderToString(tex, { throwOnError: true }), `${lang}: ${tex}`).not.toThrow()
      }
    }
  }
})

test('both languages have the same keys in every file', () => {
  for (const file of ['story', 'laws', 'explore', 'ui']) expect(keys(TEXTS.en[file]).sort(), file).toEqual(keys(TEXTS.de[file]).sort())
})

test('a line that is only a formula is a display formula', () => {
  expect(richLine('$x^2$')).toContain('katex-display')
  expect(richLine('so $x^2$ here')).not.toContain('katex-display')
})

test('prose is escaped, TeX braces survive fill', () => {
  expect(richLine('a < b & c')).toBe('a &lt; b &amp; c')
  expect(fill('{m} and $\\frac{m}{2}$', { m: '3' })).toBe('3 and $\\frac{m}{2}$')
})

test('a number never breaks from its percent sign', () => {
  expect(fill('about {p} % a year', { p: '11' })).toBe('about 11\u00a0% a year')
  expect(fill('$a % b$', {})).toBe('$a % b$')
})

test('the tour: six chapters, same ids, views and params in both languages, lay texts without TeX', () => {
  const shape = (c) => ({ id: c.id, view: c.view, params: c.params })
  expect(TEXTS.en.story).toHaveLength(6)
  expect(TEXTS.en.story.map(shape)).toEqual(TEXTS.de.story.map(shape))
  for (const lang of LANGS) {
    const story = TEXTS[lang].story
    expect(story.at(-1).view).toBe('none')
    for (const c of story) {
      expect(['tree', 'growth', 'city', 'firms', 'none']).toContain(c.view)
      for (const s of [c.title, c.lead, c.takeaway]) {
        expect(s, `${lang}: ${s}`).not.toContain('$')
        expect(s, `${lang}: ${s}`).not.toMatch(/\{\w+\}/)
      }
      expect(c.source).toBeTruthy()
    }
  }
})

test('chapter 4 draws the report run (b = 1.25, c = 0), like its cycle bars', () => {
  for (const lang of LANGS) expect(TEXTS[lang].story.find((c) => c.id === 'singularity').params.c).toBe(0)
})

test('four laws, each with short title, text, formula, source and a report link in its language', () => {
  for (const lang of LANGS) {
    const laws = TEXTS[lang].laws
    expect(laws).toHaveLength(4)
    for (const law of laws) {
      for (const k of ['title', 'short', 'says', 'formula', 'source', 'report']) expect(law[k], `${lang}: ${k}`).toBeTruthy()
      expect(law.report).toMatch(lang === 'de' ? /^reports\/[a-z]+\.html#/ : /^reports\/en\/[a-z]+\.html#/)
      expect(paragraphs(law.says).map(rich).join('') + richLine(law.formula)).not.toContain('katex-error')
    }
  }
})

test('explore: one entry per model, sliders whose default lies in their range', () => {
  for (const lang of LANGS) {
    const ex = TEXTS[lang].explore
    expect(Object.keys(ex).sort()).toEqual([...MODEL_IDS].sort())
    for (const m of MODEL_IDS) {
      for (const k of ['question', 'lead', 'reading']) expect(ex[m][k], `${lang}.${m}.${k}`).toBeTruthy()
      expect(ex[m].slider.length).toBeGreaterThan(0)
      for (const s of ex[m].slider) {
        expect(s.label).toBeTruthy()
        expect(s.min).toBeLessThan(s.max)
        expect(s.value).toBeGreaterThanOrEqual(s.min)
        expect(s.value).toBeLessThanOrEqual(s.max)
      }
    }
  }
})

test('the interface names every model and every report', () => {
  for (const lang of LANGS) {
    const ui = TEXTS[lang].ui
    for (const m of MODEL_IDS) {
      expect(ui.models[m]).toBeTruthy()
      expect(ui.reportTitles[MODEL_REPORT[m]]).toBeTruthy()
    }
    expect(ui.title).toBe(lang === 'de' ? 'Skalierung' : 'Scaling')
  }
})

test('legal links are the operator pages of volume 1', () => {
  expect(LEGAL).toEqual({ imprint: 'https://solytics.de/impressum/', privacy: 'https://solytics.de/datenschutz/' })
})

test('report links work from nested pages: relative text links resolve from the site root', () => {
  expect(siteHref('reports/en/growth.html#plateau')).toBe('/reports/en/growth.html#plateau')
  expect(siteHref('/reports/growth.html')).toBe('/reports/growth.html')
  expect(siteHref('https://example.org/')).toBe('https://example.org/')
})
