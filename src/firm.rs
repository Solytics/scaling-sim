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

/// One Euler-Maruyama step of x = ln m. Shared by `live` and `Cohort` so they cannot drift.
fn step_x(p: &FirmParams, x: f64, rng: &mut SplitMix64) -> f64 {
    let drift = p.a * ((p.b - 1.0) * x).exp() - p.c - 0.5 * p.sigma * p.sigma;
    // Same association as the original `x += drift * dt + noise`: output stays byte-identical.
    x + (drift * p.dt + p.sigma * p.dt.sqrt() * rng.next_normal())
}

fn check(p: &FirmParams, n: usize) {
    assert!(p.b <= 1.0, "b must be <= 1 (b > 1 has a finite-time singularity), got {}", p.b);
    assert!(p.floor < p.m0, "floor must be below m0, got floor {} >= m0 {}", p.floor, p.m0);
    assert!(n > 0, "n must be > 0, got 0");
}

/// Runs one firm from m0 until death below the floor or `t_max`.
fn live(p: &FirmParams, rng: &mut SplitMix64) -> FirmLife {
    let floor_x = p.floor.ln();
    let steps = (p.t_max / p.dt).round() as u64;
    let mut x = p.m0.ln();
    for i in 1..=steps {
        x = step_x(p, x, rng);
        if x < floor_x {
            return FirmLife { age: i as f64 * p.dt, dead: true, mass: x.exp() };
        }
    }
    FirmLife { age: p.t_max, dead: false, mass: x.exp() }
}

/// A cohort advanced together, one step for every living firm in firm order, from one generator.
pub struct Cohort {
    p: FirmParams,
    rng: SplitMix64,
    x: Vec<f64>,
    masses: Vec<f64>,
    alive: Vec<bool>,
    deaths: Vec<f64>,
    tick: u64,
    ticks: u64,
}

impl Cohort {
    pub fn new(p: FirmParams, n: usize, seed: u64) -> Self {
        check(&p, n);
        let ticks = (p.t_max / p.dt).round() as u64;
        Self {
            rng: SplitMix64::new(seed),
            x: vec![p.m0.ln(); n],
            masses: vec![p.m0; n],
            alive: vec![true; n],
            deaths: Vec::new(),
            tick: 0,
            ticks,
            p,
        }
    }

    /// Advances up to `steps` steps; no firm moves after it dies or after `t_max`.
    pub fn step(&mut self, steps: usize) {
        let floor_x = self.p.floor.ln();
        for _ in 0..steps {
            if self.done() {
                return;
            }
            self.tick += 1;
            let t = self.t();
            for i in 0..self.x.len() {
                if !self.alive[i] {
                    continue;
                }
                self.x[i] = step_x(&self.p, self.x[i], &mut self.rng);
                self.masses[i] = self.x[i].exp();
                if self.x[i] < floor_x {
                    self.alive[i] = false;
                    self.deaths.push(t);
                }
            }
        }
    }

    pub fn t(&self) -> f64 {
        self.tick as f64 * self.p.dt
    }

    /// Last mass of each firm, kept at death.
    pub fn masses(&self) -> &[f64] {
        &self.masses
    }

    pub fn alive(&self) -> usize {
        self.alive.iter().filter(|&&a| a).count()
    }

    /// Death times in order of death.
    pub fn deaths(&self) -> &[f64] {
        &self.deaths
    }

    pub fn done(&self) -> bool {
        self.tick >= self.ticks || self.alive() == 0
    }
}

/// Simulates `n` firms in sequence from one generator seeded with `seed`.
pub fn simulate(p: &FirmParams, n: usize, seed: u64) -> Vec<FirmLife> {
    check(p, n);
    let mut rng = SplitMix64::new(seed);
    (0..n).map(|_| live(p, &mut rng)).collect()
}
