// Post-build check: every page can be indexed on its own. Pure; scripts/check-site.mjs reads web/.
import { LEGAL } from '../content.js'
import { ORIGIN } from './site.js'

export const MIN_TEXT = 300

const ENTITIES = { amp: '&', lt: '<', gt: '>', quot: '"', '#39': "'", nbsp: ' ' }

/** Text a reader without JavaScript sees inside the mount element. */
export function visibleText(html) {
  const clean = html.replace(/<(script|style|annotation)\b[\s\S]*?<\/\1>/g, '')
  const start = clean.indexOf('<div id="app">')
  if (start < 0) return ''
  const inner = clean.slice(start + '<div id="app">'.length, clean.lastIndexOf('</div>'))
  return inner
    .replace(/<[^>]+>/g, ' ')
    .replace(/&(amp|lt|gt|quot|#39|nbsp);/g, (_, e) => ENTITIES[e])
    .replace(/\s+/g, ' ')
    .replace(/\s+([.,;:!?])/g, '$1')
    .trim()
}

const URL_CHARS = String.raw`(https?:\/\/[^"'\`\s)>]+)`
const LOADERS = [
  // tags that load: src, poster, data; stylesheets and preloads via <link href>; srcset candidates
  new RegExp(String.raw`<[a-z][^>]*?\s(?:src|poster|data)\s*=\s*["']?` + URL_CHARS, 'gi'),
  new RegExp(String.raw`<link\b[^>]*?\shref\s*=\s*["']?` + URL_CHARS, 'gi'),
  new RegExp(String.raw`[\s,"']` + URL_CHARS + String.raw`\s+\d+(?:\.\d+)?[wx]`, 'gi'),
  // CSS
  new RegExp(String.raw`url\(\s*["']?` + URL_CHARS, 'gi'),
  new RegExp(String.raw`@import\s+["']` + URL_CHARS, 'gi'),
  // scripts
  new RegExp(String.raw`\.(?:src|href)\s*=\s*["'\`]` + URL_CHARS, 'g'),
  new RegExp(String.raw`setAttribute\(\s*["'](?:src|href)["']\s*,\s*["'\`]` + URL_CHARS, 'g'),
  new RegExp(String.raw`\b(?:import|fetch)\s*\(\s*["'\`]` + URL_CHARS, 'g'),
  new RegExp(String.raw`\bfrom\s*["']` + URL_CHARS, 'g'),
]
const EMBEDDED = /data:(?:application|text)\/(?:javascript|css)(;base64)?,([^"'\s)]+)/g
const unembed = (b64, data) => (b64 ? new TextDecoder().decode(Uint8Array.from(atob(data), (c) => c.charCodeAt(0))) : decodeURIComponent(data))

const hostOf = (u) => {
  try {
    return new URL(u).host
  } catch {
    return null // a fragment like "https://" + x: no host to judge
  }
}

// Code that loads from another host only when the page switches it on: [url prefix, switch].
// Quarto embeds its axe-core checker in every report; it runs only with the `axe` format option.
const DORMANT = [['https://cdn.skypack.dev/pin/axe-core@', 'id="quarto-axe-checker-options"']]

/** URLs on other hosts that a page would load: scripts, styles, fonts, images, frames, fetches. */
export function thirdParty(html, origin = ORIGIN) {
  const found = loads(html, origin)
  return found.filter((u) => !DORMANT.some(([prefix, on]) => u.startsWith(prefix) && !html.includes(on)))
}

function loads(html, origin) {
  const host = new URL(origin).host
  const found = new Set()
  const scan = (text) => {
    for (const re of LOADERS) for (const m of text.matchAll(re)) if (![host, null].includes(hostOf(m[1]))) found.add(m[1])
    for (const m of text.matchAll(EMBEDDED)) scan(unembed(m[1], m[2]))
  }
  scan(html)
  return [...found]
}

const attr = (html, re) => re.exec(html)?.[1] ?? null

/** `pages`: [{path, html}]; returns one message per problem, empty when the site is sound. */
export function checkSite(pages, sitemapXml, origin = ORIGIN) {
  const errors = []
  const listed = new Set([...sitemapXml.matchAll(/<loc>([^<]+)<\/loc>/g)].map((m) => m[1]))
  const paths = new Set(pages.map((p) => origin + p.path))
  const titles = new Map()
  for (const { path, html } of pages) {
    const title = attr(html, /<title>([^<]*)<\/title>/)
    const canonical = attr(html, /<link rel="canonical" href="([^"]+)">/)
    const n = visibleText(html).length
    if (!title) errors.push(`${path}: no title`)
    if (n < MIN_TEXT) errors.push(`${path}: ${n} characters of visible text (min ${MIN_TEXT})`)
    for (const l of ['de', 'en', 'x-default'])
      if (!html.includes(`<link rel="alternate" hreflang="${l}" href="${origin}/`)) errors.push(`${path}: no hreflang ${l}`)
    if (!canonical) {
      errors.push(`${path}: no canonical`)
      continue
    }
    if (canonical !== origin + path) {
      if (!paths.has(canonical)) errors.push(`${path}: canonical ${canonical} is no page of the site`)
      continue
    }
    if (titles.has(title)) errors.push(`${path}: title "${title}" also on ${titles.get(title)}`)
    else titles.set(title, path)
    if (!listed.has(canonical)) errors.push(`${path}: not in the sitemap`)
  }
  return errors
}

/** Legal links (imprint, privacy) a public page lacks; German law wants both one click away. */
export const missingLegal = (html) => Object.keys(LEGAL).filter((k) => !html.includes(`href="${LEGAL[k]}"`))
