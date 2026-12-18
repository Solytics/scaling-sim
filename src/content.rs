//! The web app's texts: content/<file>.<lang>.toml, embedded as raw TOML.
//! The UI parses them (smol-toml); the main crate stays free of serde and toml.
//! tests/content.rs checks them line by line.

pub const LANGS: [&str; 2] = ["de", "en"];

/// The four TOML files of one language, by name: story, laws, explore, ui.
/// Panics on an unknown language.
pub fn raw(lang: &str) -> [(&'static str, &'static str); 4] {
    match lang {
        "de" => [
            ("story", include_str!("../content/story.de.toml")),
            ("laws", include_str!("../content/laws.de.toml")),
            ("explore", include_str!("../content/explore.de.toml")),
            ("ui", include_str!("../content/ui.de.toml")),
        ],
        "en" => [
            ("story", include_str!("../content/story.en.toml")),
            ("laws", include_str!("../content/laws.en.toml")),
            ("explore", include_str!("../content/explore.en.toml")),
            ("ui", include_str!("../content/ui.en.toml")),
        ],
        _ => panic!("unknown language: {lang}"),
    }
}
