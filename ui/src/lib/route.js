// The URL names the state, so it can be linked, indexed and the browser's Back button works:
// /<lang>/tour/<n>/ (chapters 1-based; the last one may add #law-<k>) or /<lang>/explore/<model>/.
// `/` names no language.

/** {lang, route}: lang null if the path names none, route null if it names no valid state. */
export function parseUrl(pathname, hash, opts) {
  const parts = pathname.split('/').filter((p) => p && p !== 'index.html')
  if (!parts.length) return { lang: null, route: null }
  const [lang, mode, ...rest] = parts
  if (!opts.langs.includes(lang)) return { lang: null, route: null }
  if (!mode) return { lang, route: null }
  if (mode === 'tour') return { lang, route: rest.length === 1 ? withLaw(tourRoute(rest[0], opts), hash, opts) : null }
  if (mode === 'explore') {
    const model = rest[0] ?? opts.models[0]
    return { lang, route: rest.length <= 1 && opts.models.includes(model) ? { mode, model } : null }
  }
  return { lang: null, route: null }
}

export function toPath(lang, r) {
  if (r.mode === 'tour') return `/${lang}/tour/${r.chapter}/${r.law ? `#law-${r.law}` : ''}`
  return `/${lang}/explore/${r.model}/`
}

/** Every indexable page: each chapter and each explore model, in each language. */
export const pagePaths = (opts) =>
  opts.langs.flatMap((l) => [
    ...Array.from({ length: opts.chapters }, (_, i) => `/${l}/tour/${i + 1}/`),
    ...opts.models.map((m) => `/${l}/explore/${m}/`),
  ])

function tourRoute(s, { chapters }) {
  const chapter = Number(s)
  return /^\d+$/.test(s) && chapter >= 1 && chapter <= chapters ? { mode: 'tour', chapter } : null
}

/** #law-<k> on the last chapter: the page scrolls to that law. */
function withLaw(r, hash, { chapters, laws }) {
  const law = Number(/^#law-(\d+)$/.exec(hash)?.[1])
  return r && r.chapter === chapters && law >= 1 && law <= laws ? { ...r, law } : r
}
