use scaling_sim::city::CityStats;
use scaling_sim::export::{write_city_csv, write_firm_csv, write_cycles_csv, write_growth_csv, write_wbe_csv};
use scaling_sim::firm::{FirmLife, FirmParams};
use scaling_sim::growth::Cycle;
use std::process::Command;

fn text(f: impl FnOnce(&mut Vec<u8>) -> std::io::Result<()>) -> String {
    let mut buf = Vec::new();
    f(&mut buf).unwrap();
    String::from_utf8(buf).unwrap()
}

#[test]
fn growth_header_and_rows() {
    let s = text(|o| write_growth_csv(&[(0.0, 1.0), (0.5, 1.25)], 0.75, o));
    assert_eq!(s, "b,t,m\n0.75,0,1\n0.75,0.5,1.25\n");
}

#[test]
fn cycles_header_and_rows() {
    let c = [Cycle { start: 0.0, m_start: 1.0, duration: 2.5 }];
    let s = text(|o| write_cycles_csv(&c, 1.25, o));
    assert_eq!(s, "b,cycle,start,m_start,duration\n1.25,0,0,1,2.5\n");
}

#[test]
fn city_csv_has_header_and_rows() {
    let rows = [
        CityStats { n: 100, area: 21.5, network: 30.25, interactions: 4000 },
        CityStats { n: 200, area: 34.0, network: 60.5, interactions: 9000 },
    ];
    let s = text(|o| write_city_csv(&rows, 0.6667, o));
    let lines: Vec<_> = s.lines().collect();
    assert_eq!(lines.len(), 3);
    assert_eq!(lines[0], "alpha,n,area,network,interactions");
    assert_eq!(lines[1], "0.6667,100,21.5,30.25,4000");
}

#[test]
fn firm_csv_has_header_and_rows() {
    let p = FirmParams { a: 0.1, b: 0.75, c: 0.1, sigma: 0.12, m0: 0.5, floor: 0.25, dt: 0.02, t_max: 150.0 };
    let lives = [
        FirmLife { age: 12.5, dead: true, mass: 0.2 },
        FirmLife { age: 150.0, dead: false, mass: 3.0 },
    ];
    let s = text(|o| write_firm_csv(&lives, &p, o));
    let lines: Vec<_> = s.lines().collect();
    assert_eq!(lines.len(), 3);
    assert_eq!(lines[0], "b,sigma,firm,age,dead,mass");
    assert_eq!(lines[1], "0.75,0.12,0,12.5,1,0.2");
    assert_eq!(lines[2], "0.75,0.12,1,150,0,3");
}

#[test]
fn wbe_header_and_level_zero_row() {
    let s = text(|o| write_wbe_csv(2, 0, 3, o));
    let lines: Vec<_> = s.lines().collect();
    assert_eq!(lines.len(), 5);
    assert_eq!(lines[0], "branching,poiseuille,levels,capillaries,volume,time");
    assert!(lines[1].starts_with("2,0,0,1,3.14159"), "{}", lines[1]);
}

#[test]
fn cli_writes_growth_csv() {
    let dir = std::env::temp_dir().join(format!("scaling_sim_export_{}", std::process::id()));
    let path = dir.join("x/g.csv");
    let status = Command::new(env!("CARGO_BIN_EXE_scaling_sim"))
        .args(["growth", "--b", "0.75", "--a", "1", "--c", "0.1", "--m0", "1"])
        .args(["--t-max", "1", "--dt", "0.1", "--out"])
        .arg(&path)
        .status()
        .unwrap();
    assert!(status.success());
    let csv = std::fs::read_to_string(&path).unwrap();
    assert_eq!(csv.lines().nth(1), Some("0.75,0,1"));
    std::fs::remove_dir_all(&dir).unwrap();
}
