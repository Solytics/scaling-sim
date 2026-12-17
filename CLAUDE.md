# scaling-sim

Geoffrey West's scaling theory (organisms, cities, companies) as simulation plus checks against open data. Volume 2 of the series after `~/repos/network-success-sim`. Design: [docs/superpowers/specs/2026-12-17-scaling-design.md](docs/superpowers/specs/2026-12-17-scaling-design.md).

## Rules

- Rust runs only in Docker. Never install rustup on the host. Why: Jens's decision for network-success-sim, 2026-12-07; it applies here too.
- Findings come from headless runs + CSV + R. The web app is for watching, never for measuring.
- Tests first. No commits without Jens's go.
- Copy setup and conventions from network-success-sim (Makefile, Docker, webcore, ui, content tests, reports); read its CLAUDE.md quirks before copying.
- Only open data. Record source, licence and download date for every dataset.
