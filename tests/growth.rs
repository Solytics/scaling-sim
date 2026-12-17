use scaling_sim::growth::{cycles, integrate, Growth};

const DT: f64 = 1e-3;

fn rel(a: f64, b: f64) -> f64 {
    ((a - b) / b).abs()
}

/// Value of the trajectory at time t (first point with time >= t).
fn at(traj: &[(f64, f64)], t: f64) -> f64 {
    traj.iter().find(|p| p.0 >= t).expect("t beyond trajectory").1
}

#[test]
fn sublinear_levels_off() {
    let g = Growth { a: 1.0, b: 0.75, c: 0.1 };
    assert!(rel(g.asymptote().unwrap(), 1e4) < 1e-9);
    let traj = integrate(&g, 1.0, DT, 400.0, f64::INFINITY);
    assert!(rel(at(&traj, 400.0), 1e4) < 0.01);
}

#[test]
fn matches_west_2001_solution() {
    let g = Growth { a: 1.0, b: 0.75, c: 0.1 };
    let (big_m, m0) = (1e4_f64, 1.0_f64);
    let traj = integrate(&g, m0, DT, 60.0, f64::INFINITY);
    for t in [5.0_f64, 20.0, 60.0] {
        let exact = big_m * (1.0 - (1.0 - (m0 / big_m).powf(0.25)) * (-0.1 * t / 4.0).exp()).powi(4);
        assert!(rel(at(&traj, t), exact) < 1e-4, "t={t}");
    }
}

#[test]
fn linear_is_exponential() {
    let g = Growth { a: 1.0, b: 1.0, c: 0.5 };
    let traj = integrate(&g, 2.0, DT, 4.0, f64::INFINITY);
    assert!(rel(at(&traj, 4.0), 2.0 * 2.0_f64.exp()) < 1e-4);
}

#[test]
fn superlinear_blows_up_in_finite_time() {
    let g = Growth { a: 1.0, b: 1.25, c: 0.0 };
    assert_eq!(g.blowup_time(1.0), Some(4.0));
    let traj = integrate(&g, 1.0, DT, 10.0, 1e12);
    let last = traj.last().unwrap();
    assert!((last.0 - 4.0).abs() < 0.01, "last t = {}", last.0);
    assert!(traj.iter().all(|p| p.1.is_finite()));
}

#[test]
fn cycles_shorten_geometrically() {
    let g = Growth { a: 1.0, b: 1.25, c: 0.0 };
    let cs = cycles(&g, 1.0, 10.0, 6);
    assert_eq!(cs.len(), 6);
    for w in cs.windows(2) {
        assert!(rel(w[1].duration / w[0].duration, 10.0_f64.powf(-0.25)) < 0.01);
        assert!(rel(w[1].m_start / w[0].m_start, 10.0) < 0.01);
        assert_eq!(w[1].start, w[0].start + w[0].duration);
    }
}

#[test]
#[should_panic(expected = "m0 must be > 0")]
fn rejects_nonpositive_mass() {
    integrate(&Growth { a: 1.0, b: 0.75, c: 0.1 }, 0.0, DT, 1.0, 1e9);
}
