//! Data provenance: every dataset has licence, date, hash and a bib entry with a DOI.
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
fn every_reference_has_a_doi() {
    let bib = read("analysis/references.bib");
    let entries: Vec<&str> = bib.split("\n@").skip(1).collect();
    assert!(!entries.is_empty(), "no entries");
    for e in entries {
        assert!(e.contains("\n  doi "), "no doi: {}", e.lines().next().unwrap());
    }
}
