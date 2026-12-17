//! West–Brown–Enquist supply network: a branching tree from aorta (level 0) to capillaries.

use std::f64::consts::PI;

pub struct Tree {
    pub branching: u32,
    pub levels: u32,
    /// Number of lowest levels (next to the capillaries) with Poiseuille flow.
    pub poiseuille: u32,
}

impl Tree {
    /// Metabolic rate B: one unit of flow per capillary.
    pub fn capillaries(&self) -> f64 {
        (self.branching as f64).powi(self.levels as i32)
    }

    /// Blood volume Σ nᵏ·π·rₖ²·lₖ, taken as proportional to body mass.
    pub fn volume(&self) -> f64 {
        let n = self.branching as f64;
        let (mut r, mut l, mut count) = (1.0, 1.0, self.capillaries());
        let mut volume = count * PI;
        for step in 1..=self.levels {
            // Step from level `levels - step + 1` up to its parent.
            r *= if step <= self.poiseuille { n.powf(1.0 / 3.0) } else { n.sqrt() };
            l *= n.powf(1.0 / 3.0);
            count /= n;
            volume += count * PI * r * r * l;
        }
        volume
    }

    pub fn circulation_time(&self) -> f64 {
        self.volume() / self.capillaries()
    }
}
