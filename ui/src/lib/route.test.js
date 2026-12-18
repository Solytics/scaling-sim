import { expect, test } from 'vitest'
import { pagePaths, parseUrl, toPath } from './route.js'

const opts = { chapters: 6, laws: 4, models: ['growth', 'organism', 'city', 'firms'], langs: ['de', 'en'] }

test('tour pages: language and 1-based chapter in the path', () => {
  expect(parseUrl('/en/tour/4/', '', opts)).toEqual({ lang: 'en', route: { mode: 'tour', chapter: 4 } })
  expect(parseUrl('/de/tour/6/', '', opts)).toEqual({ lang: 'de', route: { mode: 'tour', chapter: 6 } })
  expect(parseUrl('/de/tour/6', '', opts)).toEqual({ lang: 'de', route: { mode: 'tour', chapter: 6 } })
  expect(parseUrl('/en/tour/1/index.html', '', opts)).toEqual({ lang: 'en', route: { mode: 'tour', chapter: 1 } })
})

test('a bad chapter keeps the language but names no state', () => {
  for (const p of ['/en/tour/0/', '/en/tour/7/', '/en/tour/x/', '/en/tour/', '/en/tour/1/2/', '/en/'])
    expect(parseUrl(p, '', opts), p).toEqual({ lang: 'en', route: null })
})

test('explore: one page per model; the bare path opens the first model', () => {
  expect(parseUrl('/en/explore/city/', '', opts)).toEqual({ lang: 'en', route: { mode: 'explore', model: 'city' } })
  expect(parseUrl('/de/explore/firms', '', opts)).toEqual({ lang: 'de', route: { mode: 'explore', model: 'firms' } })
  expect(parseUrl('/de/explore/', '', opts)).toEqual({ lang: 'de', route: { mode: 'explore', model: 'growth' } })
  for (const p of ['/en/explore/ba/', '/en/explore/city/x/']) expect(parseUrl(p, '', opts), p).toEqual({ lang: 'en', route: null })
})

test('the site root names neither language nor state', () => {
  expect(parseUrl('/', '', opts)).toEqual({ lang: null, route: null })
  expect(parseUrl('/index.html', '', opts)).toEqual({ lang: null, route: null })
  expect(parseUrl('/', '#tour/3', opts)).toEqual({ lang: null, route: null })
})

test('unknown paths name neither language nor state', () => {
  for (const p of ['/fr/tour/1/', '/reports/', '/tour/1/', '/en/structures/random/']) expect(parseUrl(p, '', opts), p).toEqual({ lang: null, route: null })
})

test('the last chapter keeps a law in the hash, so links can land on it', () => {
  expect(parseUrl('/en/tour/6/', '#law-2', opts)).toEqual({ lang: 'en', route: { mode: 'tour', chapter: 6, law: 2 } })
  expect(parseUrl('/en/tour/3/', '#law-2', opts)).toEqual({ lang: 'en', route: { mode: 'tour', chapter: 3 } })
  expect(parseUrl('/en/tour/6/', '#law-5', opts)).toEqual({ lang: 'en', route: { mode: 'tour', chapter: 6 } })
  expect(parseUrl('/en/tour/6/', '#law-x', opts)).toEqual({ lang: 'en', route: { mode: 'tour', chapter: 6 } })
})

test('paths round-trip', () => {
  for (const [p, h] of [['/en/tour/1/', ''], ['/en/tour/4/', ''], ['/de/tour/6/', '#law-4'], ['/en/explore/organism/', ''], ['/de/explore/firms/', '']]) {
    const { lang, route } = parseUrl(p, h, opts)
    expect(toPath(lang, route)).toBe(p + h)
  }
})

test('indexable pages: every chapter and every explore model in both languages, without hash', () => {
  const paths = pagePaths(opts)
  expect(paths).toHaveLength(2 * (6 + 4))
  expect(paths).toContain('/de/tour/1/')
  expect(paths).toContain('/en/tour/6/')
  expect(paths).toContain('/en/explore/growth/')
  expect(paths).toContain('/de/explore/firms/')
  expect(new Set(paths).size).toBe(paths.length)
  expect(paths.every((p) => !p.includes('#'))).toBe(true)
})
