import { expect, test } from 'vitest'
import { checkSite, missingLegal, thirdParty, visibleText } from './sitecheck.js'

const O = 'https://scaling.solytics.de'
const words = 'Each vessel splits into two branches, level by level, down to the capillaries. '.repeat(6)
const page = (path, { title = `T ${path}`, canonical = path, text = words, hreflang = true } = {}) => ({
  path,
  html: `<html><head><title>${title}</title>
    ${canonical ? `<link rel="canonical" href="${O}${canonical}">` : ''}
    ${hreflang ? ['de', 'en', 'x-default'].map((l) => `<link rel="alternate" hreflang="${l}" href="${O}${path}">`).join('') : ''}
  </head><body><div id="app"><h1>Title</h1><p>${text}</p></div>
  <script type="module" src="/assets/x.js"></script></body></html>`,
})
const map = (...paths) => paths.map((p) => `<url><loc>${O}${p}</loc></url>`).join('')

test('visible text: tags, scripts and TeX source dropped, entities decoded, spaces collapsed', () => {
  const html = '<div id="app"><p>a &amp; <b>b</b>\n\n c</p><script>x()</script><annotation encoding="application/x-tex">k_i</annotation></div>'
  expect(visibleText(html)).toBe('a & b c')
  expect(visibleText('<div id="other">x</div>')).toBe('')
})

test('a sound site passes', () => {
  expect(checkSite([page('/'.concat('en/tour/1/')), page('/', { canonical: '/en/tour/1/', title: 'T /en/tour/1/' })], map('/en/tour/1/'))).toEqual([])
})

test('too little visible text in the mount element fails', () => {
  expect(checkSite([page('/a/', { text: 'short' })], map('/a/'))).toEqual([expect.stringMatching(/\/a\/: .*visible text/)])
})

test('duplicate titles among canonical pages fail', () => {
  const errs = checkSite([page('/a/', { title: 'Same' }), page('/b/', { title: 'Same' })], map('/a/', '/b/'))
  expect(errs).toEqual([expect.stringMatching(/\/b\/: title "Same" also on \/a\//)])
})

test('missing canonical, missing hreflang, or a page missing from the sitemap fail', () => {
  expect(checkSite([page('/a/', { canonical: null })], map('/a/'))).toEqual([expect.stringMatching(/\/a\/: no canonical/)])
  expect(checkSite([page('/a/', { hreflang: false })], map('/a/'))).toEqual([
    expect.stringMatching(/hreflang de/),
    expect.stringMatching(/hreflang en/),
    expect.stringMatching(/hreflang x-default/),
  ])
  expect(checkSite([page('/a/')], map('/b/'))).toEqual([expect.stringMatching(/\/a\/: not in the sitemap/)])
})

test('a page that points elsewhere must point to a page of the site', () => {
  expect(checkSite([page('/', { canonical: '/gone/' })], map())).toEqual([expect.stringMatching(/\/: canonical .*\/gone\/ is no page/)])
})

test('third-party resources: loaded from another host by tag, stylesheet, srcset, CSS or script', () => {
  const html = `<html xmlns="http://www.w3.org/1999/xhtml"><head>
    <link rel="canonical" href="${O}/en/tour/1/">
    <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=X">
    <script src="https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-chtml-full.js"></script>
    <script src="/mathjax/tex-chtml-full.js"></script>
    <style>@font-face { src: url('https://fonts.gstatic.com/x.woff2') } .a { background: url(data:image/png;base64,AAAA) }</style>
    <script>/* Bootstrap (https://getbootstrap.com/) */ var s = document.createElement('script'); s.src  = "https://cdn.example.net/a.js";
      el.setAttribute('href', 'https://cdn.example.net/b.css'); import('https://esm.sh/x'); fetch("https://api.example.com/y")</script>
  </head><body>
    <img srcset="/og.png 1x, https://img.example.com/a.png 2x" src="${O}/og.png">
    <iframe src="https://www.youtube.com/embed/x"></iframe>
    <a href="https://doi.org/10.1126/science.276.5309.122">DOI</a>
  </body></html>`
  expect(thirdParty(html).sort()).toEqual(
    [
      'https://fonts.googleapis.com/css2?family=X',
      'https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-chtml-full.js',
      'https://fonts.gstatic.com/x.woff2',
      'https://cdn.example.net/a.js',
      'https://cdn.example.net/b.css',
      'https://esm.sh/x',
      'https://api.example.com/y',
      'https://img.example.com/a.png',
      'https://www.youtube.com/embed/x',
    ].sort(),
  )
})

test('third-party resources hidden in embedded data: scripts and stylesheets are decoded and searched', () => {
  const js = Buffer.from('var s = document.createElement("script"); s.src = "https://cdn.jsdelivr.net/npm/x.js";').toString('base64')
  const css = encodeURIComponent('@import url("https://fonts.googleapis.com/css?family=Y");')
  const html = `<script src="data:application/javascript;base64,${js}"></script><link href="data:text/css,${css}" rel="stylesheet">`
  expect(thirdParty(html).sort()).toEqual(['https://cdn.jsdelivr.net/npm/x.js', 'https://fonts.googleapis.com/css?family=Y'])
})

test('links to other sites, same-site resources and data URIs are not third-party resources', () => {
  const html = `<link rel="alternate" hreflang="de" href="${O}/de/tour/1/"><a href="https://solytics.de/impressum/">Impressum</a>
    <script type="module" src="/assets/index.js"></script><img src="data:image/png;base64,AAAA">`
  expect(thirdParty(html)).toEqual([])
})

test("Quarto's axe-core import counts only when the page switches the axe checker on", () => {
  const js = 'async init() { const axe = (await import("https://cdn.skypack.dev/pin/axe-core@v4.10.3-x/axe-core.js")).default }'
  const page = (extra) => `<script src="data:application/javascript;base64,${Buffer.from(js).toString('base64')}"></script>${extra}`
  expect(thirdParty(page(''))).toEqual([])
  expect(thirdParty(page('<script id="quarto-axe-checker-options" type="text/plain">e30=</script>'))).toEqual([
    'https://cdn.skypack.dev/pin/axe-core@v4.10.3-x/axe-core.js',
  ])
})

test('legal links: every public page links imprint and privacy', () => {
  const both = '<a href="https://solytics.de/impressum/">Impressum</a> <a href="https://solytics.de/datenschutz/">Datenschutz</a>'
  expect(missingLegal(`<footer>${both}</footer>`)).toEqual([])
  expect(missingLegal('<footer><a href="https://solytics.de/impressum/">Impressum</a></footer>')).toEqual(['privacy'])
  expect(missingLegal('<p>https://solytics.de/impressum/ https://solytics.de/datenschutz/</p>')).toEqual(['imprint', 'privacy'])
})
