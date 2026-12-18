// Post-build check of web/: every page indexable on its own, no page loads anything from another
// host (rules: src/lib/sitecheck.js).
// --strict: every sitemap URL must exist as a file (reports included), as before publishing.
import { existsSync, readFileSync, readdirSync } from 'node:fs'
import { checkSite, missingLegal, thirdParty } from '../src/lib/sitecheck.js'
import { ORIGIN } from '../src/lib/site.js'

const web = new URL('../../web/', import.meta.url)
const strict = process.argv.includes('--strict')
const files = readdirSync(web, { recursive: true }).filter((f) => !f.startsWith('mathjax'))
const htmlPages = files
  .filter((f) => f.endsWith('index.html') && !f.startsWith('reports'))
  .map((f) => ({ path: `/${f.replace(/index\.html$/, '')}`, html: readFileSync(new URL(f, web), 'utf8') }))
const xml = readFileSync(new URL('sitemap.xml', web), 'utf8')
const errors = checkSite(htmlPages, xml)
// every page, report and app asset; MathJax is a vendor tree that loads only its own files
for (const f of files.filter((f) => /\.(html|js|css)$/.test(f)))
  for (const url of thirdParty(readFileSync(new URL(f, web), 'utf8'))) errors.push(`${f}: third-party resource ${url}`)

// every public HTML page (app, reports, 404) links imprint and privacy
for (const f of files.filter((f) => f.endsWith('.html')))
  for (const k of missingLegal(readFileSync(new URL(f, web), 'utf8'))) errors.push(`${f}: no ${k} link`)

const missing = [...xml.matchAll(/<loc>([^<]+)<\/loc>/g)]
  .map((m) => m[1].slice(ORIGIN.length))
  .filter((p) => !existsSync(new URL(`.${p}${p.endsWith('/') ? 'index.html' : ''}`, web)))
for (const p of missing) {
  if (strict) errors.push(`${p}: in the sitemap, missing in web/`)
  else console.warn(`warning: ${p} in the sitemap, missing in web/ (make report)`)
}
for (const name of ['robots.txt', 'CNAME', '404.html', 'og.png', '.nojekyll'])
  if (!existsSync(new URL(name, web))) errors.push(`${name}: missing in web/`)

if (errors.length) {
  console.error(errors.join('\n'))
  process.exit(1)
}
console.log(`site check: ${htmlPages.length} pages ok`)
