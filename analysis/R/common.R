# Shared by every report, in both languages. The calling .qmd sets `lang` ("de" or "en") first.
tr <- \(de, en) if (lang == "en") en else de
dec <- tr(",", ".")
big <- tr(".", ",")
# fixed decimals, language's decimal mark
fmt <- \(x, d = 2) format(round(x, d), decimal.mark = dec, nsmall = d)
# whole numbers with thousands separator
num <- \(x) format(x, big.mark = big, decimal.mark = dec, scientific = FALSE)
pct <- \(x, acc = 1) scales::percent(x, acc, decimal.mark = dec, big.mark = big)
# inside $…$: braces stop TeX from spacing a comma like punctuation
tex <- \(s) gsub(",", "{,}", s, fixed = TRUE)
