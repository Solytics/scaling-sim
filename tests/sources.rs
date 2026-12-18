//! Data provenance: every dataset has licence, date, hash and a bib entry with a DOI or URL.
use std::fs::read_to_string;

fn read(path: &str) -> String {
    read_to_string(path).unwrap_or_else(|e| panic!("{path}: {e}"))
}

fn is_date(s: &str) -> bool {
    let b = s.as_bytes();
    b.len() == 10
        && b.iter().enumerate().all(|(i, c)| match i {
            4 | 7 => *c == b'-',
            _ => c.is_ascii_digit(),
        })
}

#[test]
fn every_source_is_complete() {
    let bib = read("analysis/references.bib");
    let tsv = read("analysis/sources.tsv");
    let mut lines = tsv.lines();
    assert_eq!(
        lines.next(),
        Some("id\tfile\turl\tlicence\tbib\tdownloaded\tsha256")
    );
    let mut rows = 0;
    for line in lines {
        let f: Vec<&str> = line.split('\t').collect();
        assert_eq!(f.len(), 7, "7 fields: {line}");
        assert!(f.iter().all(|x| !x.is_empty()), "empty field: {line}");
        assert!(is_date(f[5]), "date: {line}");
        let sha = f[6];
        assert!(
            sha.len() == 64 && sha.bytes().all(|c| matches!(c, b'0'..=b'9' | b'a'..=b'f')),
            "sha256: {line}"
        );
        assert!(f[2].starts_with("https://"), "url: {line}");
        assert!(bib.contains(&format!("{{{},", f[4])), "bib key: {line}");
        rows += 1;
    }
    assert!(rows > 0, "no rows");
}

#[test]
fn every_reference_has_a_doi_or_url() {
    let bib = read("analysis/references.bib");
    let entries: Vec<&str> = bib.split("\n@").skip(1).collect();
    assert!(!entries.is_empty(), "no entries");
    for e in entries {
        assert!(e.contains("\n  doi ") || e.contains("\n  url "),
            "no doi or url: {}", e.lines().next().unwrap());
    }
}

#[test]
fn city_sources_are_listed() {
    let tsv = read("analysis/sources.tsv");
    let ids: Vec<&str> = tsv.lines().filter_map(|l| l.split('\t').next()).collect();
    for id in [
        "oecd_gdp", "oecd_gdppc", "oecd_patents", "oecd_area1", "oecd_area2", "vgrdl", "us_gdp",
        "us_roads", "shalizi_pop", "shalizi_gdp",
    ] {
        assert!(ids.contains(&id), "missing source: {id}");
    }
}

#[test]
fn company_sources_are_listed() {
    let tsv = read("analysis/sources.tsv");
    let bib = read("analysis/references.bib");
    let ids: Vec<&str> = tsv.lines().filter_map(|l| l.split('\t').next()).collect();
    for year in 2012..=2025 {
        for q in 1..=4 {
            let id = format!("sec_{year}q{q}");
            assert!(ids.contains(&id.as_str()), "missing source: {id}");
        }
    }
    for key in ["daepp2015", "sec2025fsds"] {
        assert!(bib.contains(&format!("{{{key},")), "missing bib key: {key}");
    }
}
