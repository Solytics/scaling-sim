use serde_json::Value;
use webcore::{City, Firms};

#[test]
fn version_is_crate_version() {
    assert_eq!(webcore::version(), "0.1.0");
}

#[test]
fn grow_is_finite_and_capped() {
    let v = webcore::grow(1.0, 1.25, 0.0, 1.0, 10.0, 1e6, 300);
    assert!(v.len() % 2 == 0 && v.len() >= 4);
    assert!(v.iter().all(|x| x.is_finite()));
    assert!(v.len() / 2 <= 330, "about 300 pairs, got {}", v.len() / 2);
    let m_last = v[v.len() - 1];
    assert!(m_last >= 1e6 && m_last < 1.1e6, "stops at the cap, got {m_last}");
}

#[test]
fn grow_plateaus_for_three_quarters() {
    // a = c: the plateau (a/c)^(1/(1-b)) is exactly 1.
    let v = webcore::grow(0.1, 0.75, 0.1, 0.01, 600.0, 1e6, 200);
    let last = v[v.len() - 1];
    assert!((last - 1.0).abs() < 0.02, "last m {last}");
}

#[test]
fn cycles_json_has_start_and_duration() {
    let v: Value = serde_json::from_str(&webcore::cycles(1.25, 10.0, 4)).unwrap();
    let a = v.as_array().unwrap();
    assert_eq!(a.len(), 4);
    assert_eq!(a[0]["start"], 0.0);
    assert!(a[1]["start"].as_f64().unwrap() > 0.0 && a[0]["duration"].as_f64().unwrap() > 0.0);
}

#[test]
fn tree_json_has_counts() {
    let v: Value = serde_json::from_str(&webcore::tree(2, 5)).unwrap();
    assert_eq!(v["counts"], serde_json::json!([1, 2, 4, 8, 16, 32]));
    assert_eq!(v["capillaries"], 32.0);
    assert!(v["exponent"].as_f64().unwrap().is_finite());
}

#[test]
fn city_edges_are_n_minus_one() {
    let c = City::new(200, 0.6667, 1);
    assert_eq!(c.points().len(), 400);
    assert_eq!(c.edges().len(), 2 * 199);
    assert!(c.radius() > 0.0);
    let paths: Value = serde_json::from_str(&c.paths(1.0)).unwrap();
    assert!(!paths.as_array().unwrap().is_empty());
}

#[test]
fn firms_step_until_done() {
    let mut f = Firms::new(0.75, 0.12, 50, 1);
    assert_eq!(f.alive(), 50);
    assert_eq!(f.masses().len(), 50);
    let mut guard = 0;
    while !f.step(500) {
        guard += 1;
        assert!(guard < 100, "never done");
    }
    assert!(f.t() > 0.0);
    assert!(f.alive() <= 50);
}

#[test]
fn facts_switch_decimal_mark() {
    let c = City::new(100, 0.6667, 1);
    let de: Value = serde_json::from_str(&c.facts("de")).unwrap();
    let en: Value = serde_json::from_str(&c.facts("en")).unwrap();
    assert_eq!(de["network"], "0,83");
    assert_eq!(en["network"], "0.83");
    assert_eq!(de["interactions"], "1,17");

    let mut f = Firms::new(0.75, 0.12, 100, 1);
    f.step(2000);
    let de: Value = serde_json::from_str(&f.facts("de")).unwrap();
    let en: Value = serde_json::from_str(&f.facts("en")).unwrap();
    assert!(de["hazard"].as_str().unwrap().contains(','));
    assert!(en["hazard"].as_str().unwrap().contains('.'));
    assert_eq!(en["plateau"], "1.0");
}

#[test]
fn firms_use_the_report_parameters() {
    let b1: Value = serde_json::from_str(&Firms::new(1.0, 0.25, 10, 1).facts("en")).unwrap();
    assert_eq!(b1["plateau"], "–");
    // without noise a firm grows at a - c: 0.05 at b = 1 only if a = 0.15
    let mut f = Firms::new(1.0, 0.0, 1, 1);
    f.step(400);
    let expected = 0.5 * (0.05 * f.t()).exp();
    let m = f.masses()[0];
    assert!(f.t() > 1.0 && (m / expected - 1.0).abs() < 0.02, "m = {m}, expected {expected} at t = {}", f.t());
}

#[test]
fn texts_have_both_languages() {
    let keys = |lang: &str| -> Vec<String> {
        let v: Value = serde_json::from_str(&webcore::texts(lang)).unwrap();
        let o = v.as_object().unwrap_or_else(|| panic!("{lang}: not an object"));
        assert!(o.values().all(|s| s.as_str().is_some_and(|s| !s.is_empty())), "{lang}: raw TOML strings");
        o.keys().cloned().collect()
    };
    assert_eq!(keys("de"), ["explore", "laws", "story", "ui"]);
    assert_eq!(keys("de"), keys("en"));
}

#[test]
#[should_panic(expected = "unknown language")]
fn texts_reject_an_unknown_language() {
    webcore::texts("fr");
}
