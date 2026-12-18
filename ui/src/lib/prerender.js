// Static HTML per URL: the page's real text inside the mount element, read by crawlers and
// readers without JavaScript; the app mounts over it. Pure; scripts/prerender.mjs writes web/.
import { LANGS, LEGAL, MODEL_IDS, MODEL_REPORT, VIEW_MODEL, escape as e, paragraphs, rich, richLine, siteHref, volume1Href } from '../content.js'
import { headTags, pageMeta, pages, reportHref, reportPaths, sitemap } from './site.js'

const MOUNT = '<div id="app"></div>'

const LINK = 'ix underline decoration-hair underline-offset-4 hover:decoration-ink'
const ROW = 'ix -mx-2 flex h-12 items-center justify-between border-t border-hair px-2 text-ui font-medium hover:bg-surface'
const a = (href, text, cls = LINK, extra = '') => `<a href="${e(href)}"${extra} class="${cls}">${text}</a>`
const row = (href, text) => a(href, `<span>${e(text)}</span><span aria-hidden="true">›</span>`, ROW)
const tour = (lang, n) => `/${lang}/tour/${n}/`
const explore = (lang, m) => `/${lang}/explore/${m}/`

function header(p, ui) {
  const other = p.lang === 'de' ? 'en' : 'de'
  const swap = p.canonical.replace(/^\/\w+\//, `/${other}/`)
  return `<header class="flex flex-wrap items-center justify-between gap-x-6 gap-y-2 border-b border-hair py-4">
  ${a(tour(p.lang, 1), e(ui.title), `${LINK} text-ui font-semibold tracking-tight`)}
  <nav aria-label="${e(ui.mode)}" class="flex flex-wrap gap-4 text-ui font-medium">
    ${a(tour(p.lang, 1), e(ui.tour))}
    ${a(explore(p.lang, MODEL_IDS[0]), e(ui.explore))}
    ${a(swap, e(ui.otherLang), LINK, ` hreflang="${other}" lang="${other}"`)}
    ${a(volume1Href(ui, p.lang), e(ui.volume1))}
  </nav>
</header>`
}

const takeaway = (ui, text) => `<aside class="mt-8 border-t-2 border-ink pt-4">
  <p class="caps text-note font-semibold">${e(ui.forYou)}</p>
  <p class="mt-2 text-takeaway font-medium tracking-tight">${e(text)}</p>
</aside>`
const source = (ui, text, cls = 'mt-6') => `<p class="${cls} text-note text-muted">${e(ui.source)}: ${e(text)}</p>`
const heading = (text) => `<h2 class="caps mt-8 border-t border-ink pt-4 text-note font-semibold">${e(text)}</h2>`

function lawList(t) {
  const laws = t.laws.map(
    (law, i) => `<li id="law-${i + 1}" class="grid grid-cols-[2.5rem_1fr] border-t border-hair py-6 first:border-ink">
  <span class="tnum text-h3 font-light" aria-hidden="true">${i + 1}</span>
  <div>
    <h2 class="text-lead font-semibold leading-snug tracking-tight">${e(law.short)}</h2>
    ${paragraphs(law.says).map((x) => `<p class="mt-2 text-body">${rich(x)}</p>`).join('\n    ')}
    <div class="mt-2">${richLine(law.formula)}</div>
    <p class="mt-2 text-ui font-medium">${a(siteHref(law.report), `${e(t.ui.report)} ›`)}</p>
    ${source(t.ui, law.source, 'mt-2')}
  </div>
</li>`,
  )
  return `<ol class="mt-8 flex flex-col">\n${laws.join('\n')}\n</ol>`
}

function chapterBody(p, t) {
  const { ui } = t
  const n = p.route.chapter
  const total = t.story.length
  const c = t.story[n - 1]
  const model = VIEW_MODEL[c.view]
  const links = model
    ? [row(explore(p.lang, model), `${ui.exploreOwn}: ${ui.models[model]}`), row(reportHref(p.lang, MODEL_REPORT[model]), ui.report)]
    : [row(explore(p.lang, MODEL_IDS[0]), ui.exploreOwn), row(volume1Href(ui, p.lang), ui.volume1)]
  const prev = n > 1 ? a(tour(p.lang, n - 1), `‹ ${e(ui.back)}`, LINK, ' rel="prev"') : '<span></span>'
  const next = n < total ? a(tour(p.lang, n + 1), `${e(ui.next)} ›`, LINK, ' rel="next"') : a(explore(p.lang, MODEL_IDS[0]), `${e(ui.explore)} ›`)
  return `<article class="pt-8">
<p class="tnum text-note font-medium tracking-label text-muted">${n} / ${total}</p>
<h1 class="mt-2 text-h3 font-semibold tracking-head lg:text-h2">${e(c.title)}</h1>
<p class="mt-4 text-lead text-ink2">${e(c.lead)}</p>
${model ? '' : lawList(t)}
${takeaway(ui, c.takeaway)}
<nav class="mt-8 flex flex-col border-b border-hair">
  ${links.join('\n  ')}
</nav>
${source(ui, c.source)}
</article>
<nav aria-label="${e(ui.tour)}" class="mt-12 flex justify-between border-t border-hair pt-6 text-btn font-semibold">${prev}${next}</nav>`
}

function exploreBody(p, t) {
  const { ui } = t
  const m = p.route.model
  const x = t.explore[m]
  const nav = MODEL_IDS.map((id) => a(explore(p.lang, id), e(ui.models[id]), LINK, id === m ? ' aria-current="page"' : ''))
  const sliders = x.slider.map(
    (s) => `<div><dt class="font-semibold">${e(s.label)}</dt><dd class="text-ink2">${e(s.help)} (${s.min}–${s.max})</dd></div>`,
  )
  return `<article class="pt-8">
<nav aria-label="${e(ui.model)}" class="flex flex-wrap gap-x-4 gap-y-2 text-ui font-medium">${nav.join('')}</nav>
<h1 class="mt-6 text-h3 font-semibold tracking-head lg:text-h2">${e(x.question)}</h1>
<p class="mt-4 text-lead text-ink2">${e(x.lead)}</p>
${heading(ui.sliders)}
<dl class="mt-4 flex flex-col gap-4 text-body">${sliders.join('')}</dl>
${heading(ui.reading)}
<p class="mt-3 text-body">${e(x.reading)}</p>
<p class="mt-6 text-note text-muted">${e(ui.watchOnly)}</p>
<nav class="mt-8 flex flex-col border-b border-hair">
  ${row(reportHref(p.lang, MODEL_REPORT[m]), ui.reportTitles[MODEL_REPORT[m]])}
  ${row(tour(p.lang, 1), ui.tour)}
</nav>
</article>`
}

/** The mount element's content for one page. `texts`: per language. */
export function pageBody(p, { texts }) {
  const t = texts[p.lang]
  const inner = { tour: chapterBody, explore: exploreBody }[p.route.mode](p, t)
  const footer = `<footer class="mt-12 text-note text-muted">${a(LEGAL.imprint, e(t.ui.imprint))} <span aria-hidden="true">·</span> ${a(LEGAL.privacy, e(t.ui.privacy))}</footer>`
  return `<div class="mx-auto box-content max-w-prose px-6 pb-16 lg:px-10">\n${header(p, t.ui)}\n<main>\n${inner}\n</main>\n${footer}\n</div>`
}

/** The built index.html with language, head lines and mount content filled in. */
export function renderPage(template, { lang, head, body }) {
  if (!template.includes(MOUNT)) throw new Error(`template has no empty mount element ${MOUNT}: run vite build first`)
  return template
    .replace(/<html lang="[^"]*">/, () => `<html lang="${lang}">`)
    .replace(/<title>[\s\S]*?<\/title>/, () => head)
    .replace(MOUNT, () => `<div id="app">${body}</div>`)
}

/** Every file to write into web/: [{file, content}], paths relative to web/. */
export function buildSite({ template, texts }) {
  const ps = pages({ chapters: texts.en.story.length, models: MODEL_IDS, langs: LANGS })
  const files = ps.map((p) => {
    const t = texts[p.lang]
    const head = headTags(pageMeta(p, t), t.ui)
    return { file: `${p.path.slice(1)}index.html`, content: renderPage(template, { lang: p.lang, head, body: pageBody(p, { texts }) }) }
  })
  const own = ps.filter((p) => p.path === p.canonical).map((p) => p.path)
  files.push({ file: 'sitemap.xml', content: sitemap([...own, ...reportPaths()]) })
  return files
}
