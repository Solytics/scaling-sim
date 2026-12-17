use clap::{Args, Parser, Subcommand};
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
        Cmd::Wbe(x) => export::write_wbe_csv(x.branching, x.poiseuille, x.max_levels, &mut create(&x.out)?),
    }
}
