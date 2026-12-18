use scaling_sim::wbe::Tree;
use std::f64::consts::PI;

/// Log-log slope of `f` against blood volume between `levels` and `levels + 1`.
fn slope(f: fn(&Tree) -> f64, n: u32, levels: u32, p: u32) -> f64 {
    let t0 = Tree { branching: n, levels, poiseuille: p };
    let t1 = Tree { branching: n, levels: levels + 1, poiseuille: p };
    (f(&t1) / f(&t0)).ln() / (t1.volume() / t0.volume()).ln()
}

fn capillaries(t: &Tree) -> f64 {
    t.capillaries()
}

fn time(t: &Tree) -> f64 {
    t.circulation_time()
}

#[test]
fn area_preserving_tends_to_three_quarters() {
    assert!((slope(capillaries, 2, 40, 0) - 0.75).abs() < 1e-3);
    assert!(slope(capillaries, 2, 5, 0) < 0.71);
}

#[test]
fn branching_ratio_does_not_matter() {
    assert!((slope(capillaries, 3, 40, 0) - 0.75).abs() < 1e-3);
}

#[test]
fn poiseuille_levels_raise_small_trees() {
    assert!(slope(capillaries, 2, 10, 8) > 0.81);
    assert!((slope(capillaries, 2, 80, 8) - 0.75).abs() < 1e-3);
}

#[test]
fn pure_poiseuille_is_near_linear() {
    assert!(slope(capillaries, 2, 40, 40) > 0.95);
}

#[test]
fn circulation_time_tends_to_quarter() {
    assert!((slope(time, 2, 40, 0) - 0.25).abs() < 1e-3);
}

#[test]
fn single_level_tree() {
    let t = Tree { branching: 2, levels: 0, poiseuille: 0 };
    assert_eq!(t.capillaries(), 1.0);
    assert!((t.volume() - PI).abs() < 1e-12);
}

#[test]
fn level_counts_are_powers() {
    let t = Tree { branching: 3, levels: 4, poiseuille: 0 };
    assert_eq!(t.level_counts(), vec![1, 3, 9, 27, 81]);
}

#[test]
fn exponent_approaches_three_quarters() {
    let t = Tree { branching: 2, levels: 30, poiseuille: 0 };
    assert!((t.exponent() - 0.75).abs() < 0.01, "{}", t.exponent());
}
