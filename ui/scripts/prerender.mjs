// After `vite build`: one index.html per URL plus sitemap.xml in web/ (logic: src/lib/prerender.js).
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { dirname } from 'node:path'
import { initSync } from '../src/wasm/webcore.js'
import { LANGS, loadTexts } from '../src/content.js'
import { buildSite } from '../src/lib/prerender.js'

const web = new URL('../../web/', import.meta.url)
initSync({ module: readFileSync(new URL('../src/wasm/webcore_bg.wasm', import.meta.url)) })
const template = readFileSync(new URL('index.html', web), 'utf8')
const files = buildSite({ template, texts: loadTexts() })

for (const l of LANGS) rmSync(new URL(`${l}/`, web), { recursive: true, force: true })
for (const { file, content } of files) {
  const path = new URL(file, web)
  mkdirSync(dirname(path.pathname), { recursive: true })
  writeFileSync(path, content)
}
console.log(`prerendered ${files.length} files into web/`)
