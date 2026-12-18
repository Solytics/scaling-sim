import { expect, test } from 'vitest'
import { ORIGIN, clip, headTags, pageMeta, pageTitle, pages, reportHref, reportPaths, sitemap } from './site.js'

const opts = { chapters: 2, models: ['growth', 'city'], langs: ['de', 'en'] }
const texts = (lang) => ({
  ui: { title: `${lang} site`, description: `${lang} site description` },
  story: [
    { title: `${lang} one`, lead: `${lang} lead one`, takeaway: 'Do this.' },
    { title: `${lang} laws`, lead: `${lang} lead two`, takeaway: 'Do that.' },
  ],
  explore: {
    growth: { question: `${lang} when?`, lead: `${lang} growth lead`, reading: 'Read it.' },
    city: { question: `${lang} what?`, lead: `${lang} city lead`, reading: 'Read that.' },
  },
})

test('pages: the root shows English chapter 1, every other page is its own canonical', () => {
  const ps = pages(opts)
  expect(ps.map((p) => p.path)).toEqual([
    '/',
    '/de/tour/1/',
    '/de/tour/2/',
    '/de/explore/growth/',
    '/de/explore/city/',
    '/en/tour/1/',
    '/en/tour/2/',
    '/en/explore/growth/',
    '/en/explore/city/',
  ])
  expect(ps[0]).toEqual({ path: '/', canonical: '/en/tour/1/', lang: 'en', route: { mode: 'tour', chapter: 1 } })
  expect(ps[3].route).toEqual({ mode: 'explore', model: 'growth' })
  for (const p of ps.slice(1)) expect(p.canonical).toBe(p.path)
})

test('titles name the page, then the site', () => {
  expect(pageTitle(texts('en'), { mode: 'tour', chapter: 2 })).toBe('en laws · en site')
  expect(pageTitle(texts('de'), { mode: 'explore', model: 'city' })).toBe('de what? · de site')
})

test('descriptions: a chapter by lead and takeaway, a model by lead and reading', () => {
  const [, de1, , , deCity] = pages(opts)
  expect(pageMeta(de1, texts('de')).description).toBe('de lead one Do this.')
  expect(pageMeta(deCity, texts('de')).description).toBe('de city lead Read that.')
})

test('meta: absolute canonical, alternates in both languages plus x-default', () => {
  const [root, de1] = pages(opts)
  const m = pageMeta(de1, texts('de'))
  expect(m.lang).toBe('de')
  expect(m.canonical).toBe(`${ORIGIN}/de/tour/1/`)
  expect(m.alternates).toEqual([
    { hreflang: 'de', href: `${ORIGIN}/de/tour/1/` },
    { hreflang: 'en', href: `${ORIGIN}/en/tour/1/` },
    { hreflang: 'x-default', href: `${ORIGIN}/en/tour/1/` },
  ])
  expect(pageMeta(root, texts('en')).canonical).toBe(`${ORIGIN}/en/tour/1/`)
})

test('descriptions stay under 160 characters and end on a whole word', () => {
  const long = 'word '.repeat(60).trim()
  const c = clip(long, 160)
  expect(c.length).toBeLessThanOrEqual(160)
  expect(c.endsWith('word…')).toBe(true)
  expect(clip('short text', 160)).toBe('short text')
})

test('head: canonical, hreflang, Open Graph and Twitter card, all escaped', () => {
  const m = { ...pageMeta(pages(opts)[5], texts('en')), title: 'A "quoted" <title>' }
  const h = headTags(m, texts('en').ui)
  expect(h).toContain('<title>A &quot;quoted&quot; &lt;title&gt;</title>')
  expect(h).toContain(`<link rel="canonical" href="${ORIGIN}/en/tour/1/">`)
  expect(h).toContain(`<link rel="alternate" hreflang="de" href="${ORIGIN}/de/tour/1/">`)
  expect(h).toContain(`<link rel="alternate" hreflang="x-default" href="${ORIGIN}/en/tour/1/">`)
  expect(h).toContain(`<meta property="og:image" content="${ORIGIN}/og.png">`)
  expect(h).toContain('<meta property="og:site_name" content="en site">')
  expect(h).toContain('<meta property="og:locale" content="en_US">')
  expect(h).toContain('<meta name="twitter:card" content="summary_large_image">')
  expect(h).toContain('<meta name="description" content="en lead one Do this.">')
})

test('the origin is the scaling site', () => {
  expect(ORIGIN).toBe('https://scaling.solytics.de')
})

test('reports: four, German in /reports/, English in /reports/en/', () => {
  expect(reportPaths()).toEqual([
    '/reports/growth.html',
    '/reports/en/growth.html',
    '/reports/organisms.html',
    '/reports/en/organisms.html',
    '/reports/cities.html',
    '/reports/en/cities.html',
    '/reports/companies.html',
    '/reports/en/companies.html',
  ])
  expect(reportHref('de', 'cities')).toBe('/reports/cities.html')
  expect(reportHref('en', 'cities')).toBe('/reports/en/cities.html')
})

test('sitemap: every canonical page and every report, absolute, never the root', () => {
  const xml = sitemap(['/en/tour/1/', '/reports/growth.html'])
  expect(xml).toMatch(/^<\?xml version="1.0" encoding="UTF-8"\?>/)
  expect(xml).toContain(`<loc>${ORIGIN}/en/tour/1/</loc>`)
  expect(xml).toContain(`<loc>${ORIGIN}/reports/growth.html</loc>`)
  expect(xml.match(/<url>/g)).toHaveLength(2)
})
