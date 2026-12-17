use clap::{Args, Parser, Subcommand};

#[derive(Parser)]
struct Cli {
    #[command(subcommand)]
    cmd: Cmd,
}

#[derive(Subcommand)]
enum Cmd {
    Growth(GrowthArgs),
    Cycles(CyclesArgs),
    Wbe(WbeArgs),
}

#[derive(Args)]
struct GrowthArgs {}

#[derive(Args)]
struct CyclesArgs {}

#[derive(Args)]
struct WbeArgs {}

fn main() {
    match Cli::parse().cmd {
        Cmd::Growth(_) | Cmd::Cycles(_) | Cmd::Wbe(_) => {}
    }
}
