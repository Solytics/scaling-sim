use clap::{Args, Parser, Subcommand};
use scaling_sim::city;
use scaling_sim::firm::{self, FirmParams};
use scaling_sim::growth::{self, Growth};
use scaling_sim::export;
use std::io::BufWriter;
use std::{fs, path::Path, path::PathBuf};

#[derive(Parser)]
struct Cli {
    #[command(subcommand)]
    cmd: Cmd,
}

#[derive(Subcommand)]
enum Cmd {
    /// Integrate dm/dt = a·m^b − c·m and write b,t,m
    Growth(GrowthArgs),
    /// Chain growth cycles (each restarts after the mass grew by `factor`)
    Cycles(CyclesArgs),
    /// West–Brown–Enquist supply network over 0..=max-levels
    Wbe(WbeArgs),
    /// Constructive cities of log-spaced sizes; writes alpha,n,area,network,interactions
    City(CityArgs),
    /// Noisy firms that die below a floor; writes b,sigma,firm,age,dead,mass
    Firms(FirmArgs),
}

#[derive(Args)]
struct GrowthArgs {
    #[arg(long, default_value_t = 1.0)]
    a: f64,
    #[arg(long)]
    b: f64,
    #[arg(long, default_value_t = 0.0)]
    c: f64,
    #[arg(long, default_value_t = 1.0)]
    m0: f64,
    #[arg(long, default_value_t = 1e-3)]
    dt: f64,
    #[arg(long)]
    t_max: f64,
    /// Stop once m reaches this mass
    #[arg(long, default_value_t = f64::INFINITY)]
    m_cap: f64,
    /// Keep every k-th point plus the last
    #[arg(long, default_value_t = 1)]
    every: usize,
    #[arg(long)]
    out: PathBuf,
}

#[derive(Args)]
struct CyclesArgs {
    #[arg(long, default_value_t = 1.0)]
    a: f64,
    #[arg(long)]
    b: f64,
    #[arg(long, default_value_t = 1.0)]
    m0: f64,
    #[arg(long, default_value_t = 10.0)]
    factor: f64,
    #[arg(long, default_value_t = 8)]
    count: usize,
    #[arg(long)]
    out: PathBuf,
}

#[derive(Args)]
struct WbeArgs {
    #[arg(long, default_value_t = 2)]
    branching: u32,
    /// Number of lowest levels with Poiseuille flow
    #[arg(long, default_value_t = 0)]
    poiseuille: u32,
    #[arg(long, default_value_t = 60)]
    max_levels: u32,
    #[arg(long)]
    out: PathBuf,
}

#[derive(Args)]
struct CityArgs {
    /// Area exponent: a city of n agents covers n^alpha
    #[arg(long)]
    alpha: f64,
    /// Travel budget per agent
    #[arg(long, default_value_t = 10.0)]
    budget: f64,
    #[arg(long)]
    n_min: usize,
    #[arg(long)]
    n_max: usize,
    #[arg(long)]
    cities: usize,
    /// City k uses seed + k
    #[arg(long)]
    seed: u64,
    #[arg(long)]
    out: PathBuf,
}

#[derive(Args)]
struct FirmArgs {
    #[arg(long)]
    a: f64,
    #[arg(long)]
    b: f64,
    #[arg(long)]
    c: f64,
    /// Multiplicative noise per unit time
    #[arg(long)]
    sigma: f64,
    #[arg(long, default_value_t = 0.5)]
    m0: f64,
    /// A firm dies when its mass falls below this
    #[arg(long, default_value_t = 0.25)]
    floor: f64,
    #[arg(long, default_value_t = 0.02)]
    dt: f64,
    #[arg(long, default_value_t = 150.0)]
    t_max: f64,
    #[arg(long)]
    n: usize,
    #[arg(long)]
    seed: u64,
    #[arg(long)]
    out: PathBuf,
}

/// `cities` sizes log-spaced from `n_min` to `n_max`, rounded, duplicates dropped.
fn log_sizes(n_min: usize, n_max: usize, cities: usize) -> Vec<usize> {
    let (lo, hi) = ((n_min as f64).ln(), (n_max as f64).ln());
    let step = if cities > 1 { (hi - lo) / (cities - 1) as f64 } else { 0.0 };
    let mut sizes: Vec<usize> = (0..cities).map(|k| (lo + k as f64 * step).exp().round() as usize).collect();
    sizes.dedup();
    sizes
}

fn create(path: &Path) -> std::io::Result<BufWriter<fs::File>> {
    if let Some(dir) = path.parent() {
        fs::create_dir_all(dir)?;
    }
    Ok(BufWriter::new(fs::File::create(path)?))
}

/// Every k-th point plus the last.
fn thin(points: Vec<(f64, f64)>, k: usize) -> Vec<(f64, f64)> {
    let last = points.len() - 1;
    points.into_iter().enumerate().filter(|(i, _)| i % k == 0 || *i == last).map(|(_, p)| p).collect()
}

fn main() -> std::io::Result<()> {
    match Cli::parse().cmd {
        Cmd::Growth(x) => {
            let g = Growth { a: x.a, b: x.b, c: x.c };
            let rows = thin(growth::integrate(&g, x.m0, x.dt, x.t_max, x.m_cap), x.every.max(1));
            export::write_growth_csv(&rows, x.b, &mut create(&x.out)?)
        }
        Cmd::Cycles(x) => {
            let g = Growth { a: x.a, b: x.b, c: 0.0 };
            export::write_cycles_csv(&growth::cycles(&g, x.m0, x.factor, x.count), x.b, &mut create(&x.out)?)
        }
        Cmd::City(x) => {
            let rows: Vec<_> = log_sizes(x.n_min, x.n_max, x.cities)
                .into_iter()
                .zip(0..)
                .map(|(n, k)| city::simulate(n, x.alpha, x.budget, x.seed + k))
                .collect();
            export::write_city_csv(&rows, x.alpha, &mut create(&x.out)?)
        }
        Cmd::Firms(x) => {
            let p = FirmParams { a: x.a, b: x.b, c: x.c, sigma: x.sigma, m0: x.m0, floor: x.floor, dt: x.dt, t_max: x.t_max };
            export::write_firm_csv(&firm::simulate(&p, x.n, x.seed), &p, &mut create(&x.out)?)
        }
        Cmd::Wbe(x) => export::write_wbe_csv(x.branching, x.poiseuille, x.max_levels, &mut create(&x.out)?),
    }
}
