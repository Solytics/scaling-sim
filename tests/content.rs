//! The app's texts (content/*.toml), read line by line: no TOML parser in the main crate.

use scaling_sim::content::{LANGS, raw};

/// One file of one language.
fn file(lang: &str, name: &str) -> &'static str {
    raw(lang)
        .iter()
        .find(|(n, _)| *n == name)
        .unwrap_or_else(|| panic!("{lang}: no {name}"))
        .1
}

/// `(path, value)` per key, with `path` = `<table>.<key>`; a table header yields `(header, "")`.
/// Multi-line strings (`"""`, `'''`) are joined into one value; quotes are stripped.
fn entries(src: &str) -> Vec<(String, String)> {
    let mut out = Vec::new();
    let mut table = String::new();
    let mut open: Option<(&str, String, String)> = None; // (delimiter, path, text so far)
    for line in src.lines() {
        if let Some((delim, path, mut text)) = open.take() {
            match line.split_once(delim) {
                Some((last, _)) => {
                    text.push_str(last);
                    out.push((path, text));
                }
                None => {
                    text.push_str(line);
                    text.push('\n');
                    open = Some((delim, path, text));
                }
            }
            continue;
        }
        let t = line.trim();
        if t.is_empty() || t.starts_with('#') {
            continue;
        }
        if t.starts_with('[') {
            table = t.trim_matches(['[', ']']).to_string();
            out.push((table.clone(), String::new()));
            continue;
        }
        let (key, val) = t
            .split_once(" = ")
            .unwrap_or_else(|| panic!("not a key: {t}"));
        let path = format!("{table}.{key}");
        let delim = ["\"\"\"", "'''"].into_iter().find(|d| val.starts_with(d));
        match delim {
            Some(d) => {
                let rest = &val[3..];
                match rest.split_once(d) {
                    Some((text, _)) => out.push((path, text.to_string())),
                    None => open = Some((d, path, format!("{rest}\n"))),
                }
            }
            None => out.push((path, val.trim_matches(['"', '\'']).to_string())),
        }
    }
    assert!(open.is_none(), "unclosed multi-line string");
    out
}

fn values<'a>(e: &'a [(String, String)], key: &str) -> Vec<&'a str> {
    e.iter()
        .filter(|(p, _)| p.rsplit('.').next() == Some(key))
        .map(|(_, v)| v.as_str())
        .collect()
}

fn words(s: &str) -> usize {
    s.split_whitespace()
        .filter(|w| w.chars().any(char::is_alphanumeric))
        .count()
}

const CHAPTERS: [&str; 6] = [
    "organism",
    "growth",
    "city",
    "singularity",
    "firms",
    "takeaways",
];
const FILES: [&str; 4] = ["story", "laws", "explore", "ui"];

#[test]
fn languages_share_chapter_ids() {
    for lang in LANGS {
        assert_eq!(
            values(&entries(file(lang, "story")), "id"),
            CHAPTERS,
            "{lang}"
        );
    }
}

#[test]
fn four_laws_each() {
    for lang in LANGS {
        let headers = file(lang, "laws")
            .lines()
            .filter(|l| l.trim() == "[[law]]")
            .count();
        assert_eq!(headers, 4, "{lang}");
    }
}

/// Every chapter and law cites a plain-text source.
#[test]
fn sources_are_not_empty() {
    for lang in LANGS {
        for (name, n) in [("story", 6), ("laws", 4)] {
            let sources = values(&entries(file(lang, name)), "source")
                .into_iter()
                .filter(|s| !s.trim().is_empty() && !s.contains(['$', '{']))
                .count();
            assert_eq!(sources, n, "{lang} {name}");
        }
    }
}

/// A key missing in one language is a failure, not an empty string on the page. Numbers,
/// views and parameters are the same in both languages; only the words differ.
#[test]
fn languages_share_keys_and_settings() {
    for name in FILES {
        let (de, en) = (entries(file("de", name)), entries(file("en", name)));
        let paths = |e: &[(String, String)]| e.iter().map(|(p, _)| p.clone()).collect::<Vec<_>>();
        assert_eq!(paths(&de), paths(&en), "{name}: keys");
        for ((p, d), (_, e)) in de.iter().zip(&en) {
            assert!(
                d.is_empty() == e.is_empty(),
                "{name} {p}: empty in one language"
            );
            let key = p.rsplit('.').next().unwrap();
            if ["id", "view", "params", "key", "min", "max", "step", "value"].contains(&key) {
                assert_eq!(d, e, "{name} {p}");
            }
        }
    }
}

/// The tour shows title, lead and takeaway as written: no TeX, no placeholders, short.
#[test]
fn lay_texts_are_short_and_plain() {
    // word limits from volume 1 (English), titles 7 for the plan's "An elephant is not a big dog";
    // German may run 10 % longer
    let limit = |lang: &str, n: usize| if lang == "de" { n + n.div_ceil(10) } else { n };
    for lang in LANGS {
        let story = entries(file(lang, "story"));
        for (key, max) in [("title", 7), ("lead", 25), ("takeaway", 30)] {
            for s in values(&story, key) {
                assert!(!s.contains(['$', '{', '\\']), "{lang} {key}: {s}");
                assert!(
                    words(s) <= limit(lang, max),
                    "{lang} {key}: {} words: {s}",
                    words(s)
                );
            }
        }
        let explore = entries(file(lang, "explore"));
        for (p, s) in &explore {
            assert!(!s.contains(['$', '{', '\\']), "{lang} explore {p}: {s}");
        }
    }
}

/// TeX sits between single dollars; an odd count leaves raw TeX on the page.
#[test]
fn tex_is_balanced_and_only_where_allowed() {
    for lang in LANGS {
        for name in FILES {
            for (p, s) in entries(file(lang, name)) {
                if s.contains('$') {
                    assert!(
                        p.ends_with(".formula") || p.ends_with(".says"),
                        "{lang} {p}: TeX"
                    );
                    assert!(s.matches('$').count() % 2 == 0, "{lang} {p}: {s}");
                }
            }
        }
    }
}

#[test]
fn every_law_has_its_fields() {
    for lang in LANGS {
        let laws = entries(file(lang, "laws"));
        for key in ["title", "short", "says", "formula", "source", "report"] {
            let v = values(&laws, key);
            assert_eq!(v.len(), 4, "{lang} {key}");
            assert!(v.iter().all(|s| !s.trim().is_empty()), "{lang} {key}");
        }
    }
}

#[test]
#[should_panic(expected = "unknown language")]
fn unknown_language_panics() {
    raw("fr");
}
