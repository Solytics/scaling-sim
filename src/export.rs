//! CSV writers for the headless runs (analysis happens in R).

use crate::city::CityStats;
use crate::firm::{FirmLife, FirmParams};
use crate::growth::Cycle;
use crate::wbe::Tree;
use std::io::{Result, Write};

pub fn write_growth_csv(rows: &[(f64, f64)], b: f64, out: &mut impl Write) -> Result<()> {
    writeln!(out, "b,t,m")?;
    for (t, m) in rows {
        writeln!(out, "{b},{t},{m}")?;
    }
    Ok(())
}

pub fn write_cycles_csv(c: &[Cycle], b: f64, out: &mut impl Write) -> Result<()> {
    writeln!(out, "b,cycle,start,m_start,duration")?;
    for (i, c) in c.iter().enumerate() {
        writeln!(out, "{b},{i},{},{},{}", c.start, c.m_start, c.duration)?;
    }
    Ok(())
}

pub fn write_wbe_csv(branching: u32, poiseuille: u32, max_levels: u32, out: &mut impl Write) -> Result<()> {
    writeln!(out, "branching,poiseuille,levels,capillaries,volume,time")?;
    for levels in 0..=max_levels {
        let t = Tree { branching, levels, poiseuille };
        writeln!(out, "{branching},{poiseuille},{levels},{},{},{}", t.capillaries(), t.volume(), t.circulation_time())?;
    }
    Ok(())
}

pub fn write_city_csv(rows: &[CityStats], alpha: f64, out: &mut impl Write) -> Result<()> {
    writeln!(out, "alpha,n,area,network,interactions")?;
    for r in rows {
        writeln!(out, "{alpha},{},{},{},{}", r.n, r.area, r.network, r.interactions)?;
    }
    Ok(())
}

pub fn write_firm_csv(lives: &[FirmLife], p: &FirmParams, out: &mut impl Write) -> Result<()> {
    writeln!(out, "b,sigma,firm,age,dead,mass")?;
    for (i, l) in lives.iter().enumerate() {
        writeln!(out, "{},{},{i},{},{},{}", p.b, p.sigma, l.age, u8::from(l.dead), l.mass)?;
    }
    Ok(())
}
