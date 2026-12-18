//! Stochastic firm: mass m grows as dm/dt = a·m^b − c·m with multiplicative noise σ·m·dW.
//! A firm dies when m falls below a floor. Simulated in x = ln m (Euler-Maruyama with Itô drift).

use crate::rng::SplitMix64;

#[derive(Debug, Clone)]
pub struct FirmParams {
    pub a: f64,
    pub b: f64,
    pub c: f64,
    pub sigma: f64,
    pub m0: f64,
    pub floor: f64,
    pub dt: f64,
    pub t_max: f64,
}

/// `age` is the death time, or `t_max` if the firm survived; `mass` is m at that moment.
#[derive(Debug, Clone, PartialEq)]
pub struct FirmLife {
    pub age: f64,
    pub dead: bool,
    pub mass: f64,
}

/// Runs one firm from m0 until death below the floor or `t_max`.
fn live(p: &FirmParams, rng: &mut SplitMix64) -> FirmLife {
    let (floor_x, sqrt_dt) = (p.floor.ln(), p.dt.sqrt());
    let steps = (p.t_max / p.dt).round() as u64;
    let mut x = p.m0.ln();
    for i in 1..=steps {
        let drift = p.a * ((p.b - 1.0) * x).exp() - p.c - 0.5 * p.sigma * p.sigma;
        x += drift * p.dt + p.sigma * sqrt_dt * rng.next_normal();
        if x < floor_x {
            return FirmLife { age: i as f64 * p.dt, dead: true, mass: x.exp() };
        }
    }
    FirmLife { age: p.t_max, dead: false, mass: x.exp() }
}

/// Simulates `n` firms in sequence from one generator seeded with `seed`.
pub fn simulate(p: &FirmParams, n: usize, seed: u64) -> Vec<FirmLife> {
    assert!(p.b <= 1.0, "b must be <= 1 (b > 1 has a finite-time singularity), got {}", p.b);
    assert!(p.floor < p.m0, "floor must be below m0, got floor {} >= m0 {}", p.floor, p.m0);
    assert!(n > 0, "n must be > 0, got 0");
    let mut rng = SplitMix64::new(seed);
    (0..n).map(|_| live(p, &mut rng)).collect()
}
