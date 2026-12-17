//! Ontogenetic growth: dm/dt = a·m^b − c·m.

pub struct Growth {
    pub a: f64,
    pub b: f64,
    pub c: f64,
}

impl Growth {
    pub fn rate(&self, m: f64) -> f64 {
        self.a * m.powf(self.b) - self.c * m
    }

    /// Plateau mass (a/c)^(1/(1−b)); exists for b < 1 and c > 0.
    pub fn asymptote(&self) -> Option<f64> {
        (self.b < 1.0 && self.c > 0.0).then(|| (self.a / self.c).powf(1.0 / (1.0 - self.b)))
    }

    /// Time until m diverges: m0^(1−b) / (a(b−1)); exists for b > 1 and c = 0.
    pub fn blowup_time(&self, m0: f64) -> Option<f64> {
        (self.b > 1.0 && self.c == 0.0).then(|| m0.powf(1.0 - self.b) / (self.a * (self.b - 1.0)))
    }

    fn rk4(&self, m: f64, h: f64) -> f64 {
        let k1 = self.rate(m);
        let k2 = self.rate(m + h / 2.0 * k1);
        let k3 = self.rate(m + h / 2.0 * k2);
        let k4 = self.rate(m + h * k3);
        m + h / 6.0 * (k1 + 2.0 * k2 + 2.0 * k3 + k4)
    }
}

/// Integrates from `m0` with RK4. The step shrinks so m grows by about 1 % at most,
/// because fixed steps overshoot near the finite-time singularity.
/// The last step lands exactly on `t_max`. Stops at `t_max` or at the first `m >= m_cap`. Returns `(t, m)` points.
pub fn integrate(g: &Growth, m0: f64, dt: f64, t_max: f64, m_cap: f64) -> Vec<(f64, f64)> {
    assert!(m0 > 0.0, "m0 must be > 0, got {m0}");
    let (mut t, mut m) = (0.0, m0);
    let mut points = vec![(t, m)];
    while t < t_max && m < m_cap {
        let r = g.rate(m).abs();
        let h = if r > 0.0 { dt.min(0.01 * m / r) } else { dt }.min(t_max - t);
        m = g.rk4(m, h);
        t += h;
        points.push((t, m));
    }
    points
}

/// One growth cycle: starts at mass `m_start` and lasts until the mass grows by `factor`.
pub struct Cycle {
    pub start: f64,
    pub m_start: f64,
    pub duration: f64,
}

/// Chains `count` cycles. Each ends at `factor · m_start` and hands over to the next
/// (West: every cycle needs a new innovation to restart growth).
/// Never returns if the mass cannot reach `factor · m` (e.g. below the plateau cap).
pub fn cycles(g: &Growth, m0: f64, factor: f64, count: usize) -> Vec<Cycle> {
    let (mut start, mut m_start) = (0.0, m0);
    let mut out = Vec::with_capacity(count);
    for _ in 0..count {
        let traj = integrate(g, m_start, 1e-3, f64::INFINITY, factor * m_start);
        let (duration, m_end) = *traj.last().unwrap();
        out.push(Cycle { start, m_start, duration });
        start += duration;
        m_start = m_end;
    }
    out
}
