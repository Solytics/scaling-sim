//! Simulation core for the web app, exported to JS through wasm-bindgen.
//! Model facts only: counts, model exponents, the plateau, the run's hazard. Never a fit.
use scaling_sim::city::{self, Layout};
use scaling_sim::firm::{Cohort, FirmParams};
use scaling_sim::growth::{self, Growth};
use scaling_sim::wbe::Tree;
use std::collections::BTreeMap;
use wasm_bindgen::prelude::*;

/// Smoke export: the crate version.
#[wasm_bindgen]
pub fn version() -> String {
    env!("CARGO_PKG_VERSION").to_string()
}

/// A number with `dec` decimals: decimal comma in German, decimal point otherwise.
fn num(x: f64, dec: usize, lang: &str) -> String {
    let s = format!("{x:.dec$}");
    if lang == "de" { s.replace('.', ",") } else { s }
}

fn facts_json(facts: BTreeMap<&str, String>) -> String {
    serde_json::to_string(&facts).expect("facts json")
}

/// Growth curve dm/dt = a·m^b − c·m as flat `[t0, m0, t1, m1, …]`, about `points` pairs.
/// Non-finite pairs are dropped. Stops at `t_max` or at `m_cap`.
#[wasm_bindgen]
pub fn grow(a: f64, b: f64, c: f64, m0: f64, t_max: f64, m_cap: f64, points: u32) -> Vec<f64> {
    let points = points.max(2) as usize;
    let traj = growth::integrate(&Growth { a, b, c }, m0, t_max / points as f64, t_max, m_cap);
    // The integrator shrinks its step near a blow-up; thin the result to about `points`.
    let stride = traj.len().div_ceil(points).max(1);
    let last = traj.len() - 1;
    traj.iter()
        .enumerate()
        .filter(|(i, _)| i % stride == 0 || *i == last)
        .map(|(_, p)| p)
        .filter(|(t, m)| t.is_finite() && m.is_finite())
        .flat_map(|&(t, m)| [t, m])
        .collect()
}

/// Growth cycles of the b > 1 model (a = 1, c = 0, m0 = 1) as `[{start, duration}, …]`.
#[wasm_bindgen]
pub fn cycles(b: f64, factor: f64, count: u32) -> String {
    let cs = growth::cycles(&Growth { a: 1.0, b, c: 0.0 }, 1.0, factor, count as usize);
    let v: Vec<_> = cs.iter().map(|c| serde_json::json!({"start": c.start, "duration": c.duration})).collect();
    serde_json::to_string(&v).expect("cycles json")
}

/// The branching network (area-preserving, no Poiseuille levels): `{counts, exponent, capillaries}`.
#[wasm_bindgen]
pub fn tree(branching: u32, levels: u32) -> String {
    let t = Tree { branching, levels, poiseuille: 0 };
    serde_json::json!({
        "counts": t.level_counts(),
        "exponent": t.exponent(),
        "capillaries": t.capillaries(),
    })
    .to_string()
}

/// A constructive city: agents, roads (minimum spanning tree), walkers.
#[wasm_bindgen]
pub struct City {
    layout: Layout,
    alpha: f64,
    seed: u64,
}

#[wasm_bindgen]
impl City {
    #[wasm_bindgen(constructor)]
    pub fn new(n: u32, alpha: f64, seed: u32) -> City {
        let seed = seed.into();
        City { layout: city::layout(n as usize, alpha, seed), alpha, seed }
    }

    /// Flat x, y per agent.
    pub fn points(&self) -> Vec<f64> {
        self.layout.points.iter().flat_map(|&(x, y)| [x, y]).collect()
    }

    /// Flat node-index pairs, one per road.
    pub fn edges(&self) -> Vec<u32> {
        self.layout.edges.iter().flat_map(|&(u, v)| [u as u32, v as u32]).collect()
    }

    pub fn radius(&self) -> f64 {
        self.layout.radius
    }

    /// Every walker's node path for a travel budget, as a JSON array of node arrays.
    pub fn paths(&self, budget: f64) -> String {
        serde_json::to_string(&city::walkers(&self.layout, budget, self.seed)).expect("paths json")
    }

    /// Model facts: n, alpha, roads, network exponent (1+α)/2, interaction exponent (3−α)/2.
    pub fn facts(&self, lang: &str) -> String {
        facts_json(BTreeMap::from([
            ("n", self.layout.points.len().to_string()),
            ("alpha", num(self.alpha, 2, lang)),
            ("roads", self.layout.edges.len().to_string()),
            ("network", num((1.0 + self.alpha) / 2.0, 2, lang)),
            ("interactions", num((3.0 - self.alpha) / 2.0, 2, lang)),
        ]))
    }
}

const DT: f64 = 0.02;

/// A cohort of firms with the parameters of the companies report.
#[wasm_bindgen]
pub struct Firms {
    cohort: Cohort,
    g: Growth,
    n: usize,
    firm_time: f64,
}

#[wasm_bindgen]
impl Firms {
    /// a = c = 0.1 for b < 1; a = 0.15 only at b = 1 (c stays 0.1).
    #[wasm_bindgen(constructor)]
    pub fn new(b: f64, sigma: f64, n: u32, seed: u32) -> Firms {
        let a = if b == 1.0 { 0.15 } else { 0.1 };
        let p = FirmParams { a, b, c: 0.1, sigma, m0: 0.5, floor: 0.25, dt: DT, t_max: 150.0 };
        Firms { cohort: Cohort::new(p, n as usize, seed.into()), g: Growth { a, b, c: 0.1 }, n: n as usize, firm_time: 0.0 }
    }

    /// Advances up to `steps` steps; true once the cohort is done.
    pub fn step(&mut self, steps: u32) -> bool {
        for _ in 0..steps {
            if self.cohort.done() {
                break;
            }
            self.firm_time += self.cohort.alive() as f64 * DT;
            self.cohort.step(1);
        }
        self.cohort.done()
    }

    pub fn t(&self) -> f64 {
        self.cohort.t()
    }

    pub fn masses(&self) -> Vec<f64> {
        self.cohort.masses().to_vec()
    }

    pub fn alive(&self) -> u32 {
        self.cohort.alive() as u32
    }

    /// Model facts: n, alive, dead, t, plateau (a/c)^(1/(1−b)) or "–", hazard = deaths ÷ firm-time so far.
    pub fn facts(&self, lang: &str) -> String {
        let dead = self.cohort.deaths().len();
        let hazard = if self.firm_time > 0.0 { dead as f64 / self.firm_time } else { 0.0 };
        facts_json(BTreeMap::from([
            ("n", self.n.to_string()),
            ("alive", self.cohort.alive().to_string()),
            ("dead", dead.to_string()),
            ("t", num(self.cohort.t(), 1, lang)),
            ("plateau", self.g.asymptote().map_or("–".to_string(), |m| num(m, 1, lang))),
            ("hazard", num(hazard, 4, lang)),
        ]))
    }
}

/// The app's texts of one language as JSON `{story, laws, explore, ui}`, each a raw TOML string
/// (content/*.toml); the UI parses them. Panics on an unknown language.
#[wasm_bindgen]
pub fn texts(lang: &str) -> String {
    let files: serde_json::Map<String, serde_json::Value> = scaling_sim::content::raw(lang)
        .into_iter()
        .map(|(name, toml)| (name.to_string(), toml.into()))
        .collect();
    serde_json::Value::Object(files).to_string()
}
