//! Each report exists in German (analysis/<r>.qmd) and English (analysis/en/<r>.qmd), with the
//! same anchors and chunks; the code lives once in analysis/R/<r>.R.

use std::collections::BTreeSet;
use std::fs;

const LANGS: [&str; 2] = ["de", "en"];
const REPORTS: [&str; 4] = ["growth", "organisms", "cities", "companies"];

fn read(path: &str) -> String {
    fs::read_to_string(format!("{}/{path}", env!("CARGO_MANIFEST_DIR")))
        .unwrap_or_else(|e| panic!("{path}: {e}"))
}

/// The qmd source for a report in one language.
fn qmd(lang: &str, report: &str) -> String {
    match lang {
        "de" => read(&format!("analysis/{report}.qmd")),
        _ => read(&format!("analysis/{lang}/{report}.qmd")),
    }
}

fn anchors(src: &str) -> BTreeSet<String> {
    src.split("{#")
        .skip(1)
        .filter_map(|s| s.split_once('}').map(|(id, _)| id.to_string()))
        .collect()
}

fn chunk_labels(src: &str) -> Vec<String> {
    src.lines()
        .filter_map(|l| l.strip_prefix("#| label: "))
        .map(str::to_string)
        .collect()
}

#[test]
fn languages_share_anchors_and_chunks() {
    for r in REPORTS {
        let (de, en) = (qmd("de", r), qmd("en", r));
        assert_eq!(anchors(&de), anchors(&en), "{r}: anchors");
        assert_eq!(chunk_labels(&de), chunk_labels(&en), "{r}: chunks");
        assert!(!chunk_labels(&de).is_empty(), "{r}: no chunks");
    }
}

/// Code lives once: every chunk label has a section in analysis/R/<r>.R, and the prose files
/// carry no code of their own.
#[test]
fn code_lives_in_one_r_file() {
    for r in REPORTS {
        let code = read(&format!("analysis/R/{r}.R"));
        for lang in LANGS {
            let src = qmd(lang, r);
            for label in chunk_labels(&src) {
                assert!(
                    code.contains(&format!("## ---- {label}\n")),
                    "{r}: no code for {label}"
                );
            }
            for chunk in src.split("```{r}").skip(1) {
                let body = chunk.split("```").next().unwrap();
                let code_lines = body
                    .lines()
                    .filter(|l| !l.trim().is_empty() && !l.starts_with("#|"));
                let loader = body.contains("read_chunk");
                assert!(
                    loader || code_lines.count() == 0,
                    "{lang} {r}: code in prose:\n{body}"
                );
            }
        }
    }
}

/// Every law card links a report section in its own language: `reports/<r>.html#a` (German)
/// or `reports/en/<r>.html#a` (English), and the anchor exists in that qmd.
#[test]
fn app_links_land_on_an_anchor_in_their_language() {
    for lang in LANGS {
        let prefix = if lang == "de" {
            "reports/".to_string()
        } else {
            format!("reports/{lang}/")
        };
        let laws = scaling_sim::content::raw(lang)
            .into_iter()
            .find(|(name, _)| *name == "laws")
            .unwrap()
            .1;
        let links: Vec<&str> = laws
            .lines()
            .filter_map(|l| l.trim().strip_prefix("report = "))
            .map(|v| v.trim_matches('"'))
            .collect();
        assert_eq!(links.len(), 4, "{lang}: one link per law");
        for link in links {
            let rest = link
                .strip_prefix(&prefix)
                .unwrap_or_else(|| panic!("{lang} {link}: not under {prefix}"));
            let (file, anchor) = rest.split_once('#').unwrap_or_else(|| panic!("{lang} {link}: no anchor"));
            let report = file.strip_suffix(".html").expect("html link");
            assert!(REPORTS.contains(&report), "{lang} {link}: unknown report");
            assert!(
                anchors(&qmd(lang, report)).contains(anchor),
                "{lang} {link}: no anchor"
            );
        }
    }
}
