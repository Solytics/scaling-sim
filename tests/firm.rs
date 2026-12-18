use scaling_sim::firm::{Cohort, FirmLife, FirmParams, simulate};
use scaling_sim::rng::SplitMix64;

fn base() -> FirmParams {
    FirmParams { a: 0.1, b: 0.75, c: 0.1, sigma: 0.16, m0: 0.5, floor: 0.25, dt: 0.02, t_max: 150.0 }
}

/// Deaths in [lo, hi) per firm still alive at lo, per unit time.
fn hazard(lives: &[FirmLife], lo: f64, hi: f64) -> f64 {
    let deaths = lives.iter().filter(|l| l.dead && l.age >= lo && l.age < hi).count();
    let at_risk = lives.iter().filter(|l| l.age >= lo).count();
    deaths as f64 / at_risk as f64 / (hi - lo)
}

#[test]
fn normal_has_unit_moments() {
    let mut r = SplitMix64::new(1);
    let xs: Vec<f64> = (0..100_000).map(|_| r.next_normal()).collect();
    let n = xs.len() as f64;
    let mean = xs.iter().sum::<f64>() / n;
    let var = xs.iter().map(|x| (x - mean).powi(2)).sum::<f64>() / n;
    assert!(mean.abs() < 0.01, "mean {mean}");
    assert!((var - 1.0).abs() < 0.02, "variance {var}");
}

#[test]
fn noise_free_firm_reaches_plateau() {
    // Relaxation time 1/(c(1-b)) = 40, so t_max = 150 is too short.
    let p = FirmParams { sigma: 0.0, t_max: 300.0, ..base() };
    let lives = simulate(&p, 10, 1);
    assert_eq!(lives.len(), 10);
    for l in &lives {
        assert!(!l.dead);
        assert!((l.mass - 1.0).abs() < 0.01, "mass {}", l.mass);
    }
}

#[test]
fn sublinear_firms_keep_dying() {
    let lives = simulate(&base(), 4000, 1);
    let (late, early) = (hazard(&lives, 75.0, 150.0), hazard(&lives, 10.0, 25.0));
    println!("sublinear hazard late {late}, early {early}, ratio {}", late / early);
    assert!(late > 0.003, "late hazard {late}");
    assert!(late / early > 0.3, "ratio {}", late / early);
}

#[test]
fn linear_firms_stop_dying() {
    let p = FirmParams { b: 1.0, a: 0.15, sigma: 0.25, ..base() };
    let lives = simulate(&p, 4000, 1);
    let (late, early) = (hazard(&lives, 75.0, 150.0), hazard(&lives, 10.0, 25.0));
    println!("linear hazard late {late}, early {early}, ratio {}", late / early);
    assert!(late / early < 0.25, "ratio {}", late / early);
}

#[test]
fn same_seed_same_firms() {
    let p = base();
    assert_eq!(simulate(&p, 50, 1), simulate(&p, 50, 1));
    assert_ne!(simulate(&p, 50, 1), simulate(&p, 50, 2));
}

#[test]
#[should_panic(expected = "b must be <= 1 (b > 1 has a finite-time singularity), got 1.2")]
fn superlinear_panics() {
    simulate(&FirmParams { b: 1.2, ..base() }, 1, 1);
}

#[test]
#[should_panic(expected = "floor must be below m0, got floor 0.5 >= m0 0.5")]
fn floor_above_start_panics() {
    simulate(&FirmParams { floor: 0.5, ..base() }, 1, 1);
}

#[test]
#[should_panic(expected = "n must be > 0, got 0")]
fn zero_firms_panics() {
    simulate(&base(), 0, 1);
}

#[test]
fn cohort_matches_floor_rule() {
    let p = base();
    let mut c = Cohort::new(p.clone(), 300, 1);
    for _ in 0..20 {
        c.step(50);
        for (i, m) in c.masses().iter().enumerate() {
            assert!(*m > 0.0, "firm {i} has mass {m}");
        }
        let alive_ok = c.masses().iter().filter(|&&m| m >= p.floor).count();
        assert!(alive_ok >= c.alive(), "an alive firm sits below the floor");
    }
}

#[test]
fn cohort_all_dead_is_done() {
    let p = FirmParams { sigma: 0.3, floor: 0.45, m0: 0.5, ..base() };
    let mut c = Cohort::new(p, 200, 1);
    c.step(10_000);
    assert_eq!(c.alive(), 0);
    assert!(c.done());
    assert_eq!(c.deaths().len(), 200);
}

#[test]
fn cohort_noise_free_reaches_plateau() {
    let p = FirmParams { sigma: 0.0, t_max: 300.0, ..base() };
    let mut c = Cohort::new(p, 10, 1);
    c.step(1_000_000);
    assert!(c.done());
    assert!(c.masses().iter().all(|m| (m - 1.0).abs() < 0.01), "{:?}", c.masses());
}

#[test]
fn cohort_same_seed_same_state() {
    let run = || {
        let mut c = Cohort::new(base(), 100, 7);
        c.step(500);
        (c.masses().to_vec(), c.deaths().to_vec(), c.t())
    };
    assert_eq!(run(), run());
}

#[test]
#[should_panic(expected = "b must be <= 1")]
fn cohort_superlinear_panics() {
    Cohort::new(FirmParams { b: 1.25, ..base() }, 10, 1);
}

#[test]
#[should_panic(expected = "floor must be below m0")]
fn cohort_floor_above_start_panics() {
    Cohort::new(FirmParams { floor: 0.6, ..base() }, 10, 1);
}

#[test]
#[should_panic(expected = "n must be > 0")]
fn cohort_zero_firms_panics() {
    Cohort::new(base(), 0, 1);
}
