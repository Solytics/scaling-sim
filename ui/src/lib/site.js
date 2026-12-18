// What search engines and link previews read: pages, titles, descriptions, canonical and
// hreflang links, sitemap. Shared by the prerender (Node) and the app (document.title).
import { escape } from '../content.js'
import { pagePaths } from './route.js'

export const ORIGIN = 'https://scaling.solytics.de'
export const REPORTS = ['growth', 'organisms', 'cities', 'companies']
/** German reports live in /reports/, English ones in /reports/en/. */
export const reportHref = (lang, r) => (lang === 'de' ? `/reports/${r}.html` : `/reports/en/${r}.html`)
export const reportPaths = () => REPORTS.flatMap((r) => [reportHref('de', r), reportHref('en', r)])

const routeOf = (path) => {
  const [, , mode, x] = path.split('/')
  return mode === 'tour' ? { mode, chapter: Number(x) } : { mode, model: x }
}
const page = (path) => ({ path, canonical: path, lang: path.split('/')[1], route: routeOf(path) })

/** Every page to write. The root shows English chapter 1 and points to it as canonical. */
export function pages(opts) {
  return [{ ...page('/en/tour/1/'), path: '/' }, ...pagePaths(opts).map(page)]
}

/** `texts`: {story, explore, ui} of one language. */
export function pageTitle(texts, route) {
  const name = route.mode === 'tour' ? texts.story[route.chapter - 1].title : texts.explore[route.model].question
  return `${name} · ${texts.ui.title}`
}

/** At most `max` characters, cut after a whole word. */
export function clip(s, max) {
  if (s.length <= max) return s
  return `${s.slice(0, max - 1).replace(/\s+\S*$/, '')}…`
}

const swapLang = (path, lang) => path.replace(/^\/\w+\//, `/${lang}/`)

export function pageMeta(p, texts) {
  const r = p.route
  const c = r.mode === 'tour' ? texts.story[r.chapter - 1] : texts.explore[r.model]
  return {
    lang: p.lang,
    title: pageTitle(texts, r),
    description: clip(r.mode === 'tour' ? `${c.lead} ${c.takeaway}` : `${c.lead} ${c.reading}`, 160),
    canonical: ORIGIN + p.canonical,
    alternates: [
      ...['de', 'en'].map((l) => ({ hreflang: l, href: ORIGIN + swapLang(p.canonical, l) })),
      { hreflang: 'x-default', href: ORIGIN + swapLang(p.canonical, 'en') },
    ],
  }
}

/** The <head> lines that replace the template's <title>. */
export function headTags(m, ui) {
  const a = (s) => escape(s)
  const locale = (l) => (l === 'de' ? 'de_DE' : 'en_US')
  return [
    `<title>${a(m.title)}</title>`,
    `<meta name="description" content="${a(m.description)}">`,
    `<link rel="canonical" href="${m.canonical}">`,
    ...m.alternates.map((x) => `<link rel="alternate" hreflang="${x.hreflang}" href="${x.href}">`),
    `<meta property="og:type" content="website">`,
    `<meta property="og:site_name" content="${a(ui.title)}">`,
    `<meta property="og:title" content="${a(m.title)}">`,
    `<meta property="og:description" content="${a(m.description)}">`,
    `<meta property="og:url" content="${m.canonical}">`,
    `<meta property="og:locale" content="${locale(m.lang)}">`,
    `<meta property="og:locale:alternate" content="${locale(m.lang === 'de' ? 'en' : 'de')}">`,
    `<meta property="og:image" content="${ORIGIN}/og.png">`,
    `<meta property="og:image:width" content="1200">`,
    `<meta property="og:image:height" content="630">`,
    `<meta name="twitter:card" content="summary_large_image">`,
  ].join('\n    ')
}

export function sitemap(paths) {
  const urls = paths.map((p) => `  <url><loc>${ORIGIN}${p}</loc></url>`).join('\n')
  return `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls}\n</urlset>\n`
}
