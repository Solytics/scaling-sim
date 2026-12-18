// The prerendered pages carry the page's real text, so crawlers and readers without JS see it.
import { readFileSync } from 'node:fs'
import { beforeAll, expect, test } from 'vitest'
import { initSync } from '../wasm/webcore.js'
import { LANGS, LEGAL, MODEL_IDS, MODEL_REPORT, escape, loadTexts, paragraphs, rich, siteHref } from '../content.js'
import { buildSite, pageBody, renderPage } from './prerender.js'
import { ORIGIN, pages, reportHref, reportPaths } from './site.js'
import { checkSite, visibleText } from './sitecheck.js'

const TEMPLATE = readFileSync(new URL('../../index.html', import.meta.url), 'utf8')
let TEXTS, OPTS
beforeAll(() => {
  initSync({ module: readFileSync(new URL('../wasm/webcore_bg.wasm', import.meta.url)) })
  TEXTS = loadTexts()
  OPTS = { chapters: TEXTS.en.story.length, models: MODEL_IDS, langs: LANGS }
})
const body = (path) => pageBody(pages(OPTS).find((x) => x.path === path), { texts: TEXTS })

test('a chapter page: number, title, lead, takeaway, source', () => {
  for (const lang of LANGS) {
    const c = TEXTS[lang].story[3]
    const html = body(`/${lang}/tour/4/`)
    expect(html).toContain('4 / 6')
    expect(html).toContain('<h1')
    for (const s of [c.title, c.lead, c.takeaway, c.source]) expect(html).toContain(escape(s))
  }
})

test('chapter pages link to their neighbours, the other language, Explore and volume 1', () => {
  const html = body('/en/tour/3/')
  expect(html).toContain('href="/en/tour/2/"')
  expect(html).toContain('href="/en/tour/4/"')
  expect(html).toContain('href="/de/tour/3/" hreflang="de" lang="de"')
  expect(html).toContain('href="/en/explore/growth/"')
  expect(html).toContain('href="https://network.solytics.de/en/tour/1/"')
  expect(body('/de/tour/1/')).toContain('href="https://network.solytics.de/de/tour/1/"')
  expect(body('/en/tour/6/')).not.toContain('rel="next"')
})

test('the last chapter lists the four laws with text, formula, source and report link', () => {
  for (const lang of LANGS) {
    const html = body(`/${lang}/tour/6/`)
    TEXTS[lang].laws.forEach((law, i) => {
      expect(html).toContain(`id="law-${i + 1}"`)
      for (const s of [law.short, law.source]) expect(html).toContain(escape(s))
      for (const p of paragraphs(law.says)) expect(html).toContain(rich(p))
      expect(html).toContain(`href="${siteHref(law.report)}"`)
    })
    expect(html).not.toContain('katex-error')
  }
})

test('an explore page: question, lead, sliders, reading, its report; links to the other models', () => {
  for (const lang of LANGS)
    for (const m of MODEL_IDS) {
      const e = TEXTS[lang].explore[m]
      const html = body(`/${lang}/explore/${m}/`)
      for (const s of [e.question, e.lead, e.reading]) expect(html).toContain(escape(s))
      for (const s of e.slider) expect(html).toContain(escape(s.label))
      expect(html).toContain(`href="${reportHref(lang, MODEL_REPORT[m])}"`)
      for (const other of MODEL_IDS) expect(html).toContain(`href="/${lang}/explore/${other}/"`)
      expect(html).toContain('aria-current="page"')
    }
})

test('every page: at least 300 characters of text, imprint and privacy in its footer, no placeholder', () => {
  for (const p of pages(OPTS)) {
    const html = body(p.path)
    const text = visibleText(`<div id="app">${html}</div>`)
    expect(text.length, p.path).toBeGreaterThanOrEqual(300)
    expect(text, p.path).not.toMatch(/\{\w+\}/)
    const footer = html.slice(html.indexOf('<footer'))
    const ui = TEXTS[p.lang].ui
    expect(footer).toContain(`href="${LEGAL.imprint}"`)
    expect(footer).toContain(`>${ui.imprint}</a>`)
    expect(footer).toContain(`href="${LEGAL.privacy}"`)
    expect(footer).toContain(`>${ui.privacy}</a>`)
  }
})

test('renderPage fills language, head and the mount element of the built template', () => {
  const html = renderPage(TEMPLATE, { lang: 'de', head: '<title>T</title>', body: '<p>hello</p>' })
  expect(html).toContain('<html lang="de">')
  expect(html).toContain('<title>T</title>')
  expect(html).toContain('<div id="app"><p>hello</p></div>')
  expect(() => renderPage(html, { lang: 'en', head: '', body: '' })).toThrow(/mount/)
})

test('the built site: one page per URL plus sitemap, and it passes the post-build check', () => {
  const files = buildSite({ template: TEMPLATE, texts: TEXTS })
  const names = files.map((f) => f.file)
  expect(names).toContain('index.html')
  expect(names).toContain('en/tour/6/index.html')
  expect(names).toContain('de/explore/organism/index.html')
  expect(names).toContain('sitemap.xml')
  expect(names).toHaveLength(1 + 2 * (6 + 4) + 1)
  const xml = files.find((f) => f.file === 'sitemap.xml').content
  for (const r of reportPaths()) expect(xml).toContain(`<loc>${ORIGIN}${r}</loc>`)
  const site = files.filter((f) => f.file.endsWith('.html')).map((f) => ({ path: `/${f.file.replace(/index\.html$/, '')}`, html: f.content }))
  expect(checkSite(site, xml)).toEqual([])
  const root = site.find((p) => p.path === '/').html
  expect(root).toContain('<html lang="en">')
  expect(root).toContain(`<link rel="canonical" href="${ORIGIN}/en/tour/1/">`)
})
