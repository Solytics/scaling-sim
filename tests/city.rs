use scaling_sim::city::{CityStats, interactions, layout, settle, simulate, spanning_tree, walkers};
use scaling_sim::rng::SplitMix64;

const SIZES: [usize; 6] = [200, 400, 800, 1600, 3200, 6400];

/// OLS slope of ln y on ln x.
fn slope(xs: &[f64], ys: &[f64]) -> f64 {
    let lx: Vec<f64> = xs.iter().map(|x| x.ln()).collect();
    let ly: Vec<f64> = ys.iter().map(|y| y.ln()).collect();
    let k = lx.len() as f64;
    let (mx, my) = (lx.iter().sum::<f64>() / k, ly.iter().sum::<f64>() / k);
    let sxy: f64 = lx.iter().zip(&ly).map(|(x, y)| (x - mx) * (y - my)).sum();
    let sxx: f64 = lx.iter().map(|x| (x - mx).powi(2)).sum();
    sxy / sxx
}

fn runs(alpha: f64) -> Vec<CityStats> {
    SIZES.iter().map(|&n| simulate(n, alpha, 10.0, 1)).collect()
}

fn slopes(alpha: f64) -> (f64, f64) {
    let rows = runs(alpha);
    let n: Vec<f64> = rows.iter().map(|r| r.n as f64).collect();
    let net: Vec<f64> = rows.iter().map(|r| r.network).collect();
    let int: Vec<f64> = rows.iter().map(|r| r.interactions as f64).collect();
    (slope(&n, &net), slope(&n, &int))
}

#[test]
fn rng_is_deterministic_and_uniform() {
    let (mut a, mut b) = (SplitMix64::new(42), SplitMix64::new(42));
    for _ in 0..100 {
        assert_eq!(a.next_u64(), b.next_u64());
    }
    let mut r = SplitMix64::new(7);
    let draws: Vec<f64> = (0..100_000).map(|_| r.next_f64()).collect();
    assert!(draws.iter().all(|&x| (0.0..1.0).contains(&x)));
    let mean = draws.iter().sum::<f64>() / draws.len() as f64;
    assert!((mean - 0.5).abs() < 0.005, "mean {mean}");
}

#[test]
fn rng_matches_splitmix64_reference() {
    // Reference values from an independent SplitMix64 (Vigna's constants), seed 0.
    let mut r = SplitMix64::new(0);
    assert_eq!(r.next_u64(), 0xE220A8397B1DCDAF);
    assert_eq!(r.next_u64(), 0x6E789E6AA1B965F4);
    assert_eq!(r.next_u64(), 0x06C45D188009454F);
}

#[test]
fn settle_fills_disc() {
    let mut rng = SplitMix64::new(3);
    let pts = settle(1000, 0.5, &mut rng);
    let r2 = 1000f64.powf(0.5) / std::f64::consts::PI;
    assert_eq!(pts.len(), 1000);
    assert!(pts.iter().all(|&(x, y)| (x * x + y * y).sqrt() <= r2.sqrt() + 1e-12));
    let mean = pts.iter().map(|&(x, y)| x * x + y * y).sum::<f64>() / 1000.0;
    assert!((mean / (r2 / 2.0) - 1.0).abs() < 0.05, "mean {mean} vs {}", r2 / 2.0);
}

#[test]
fn tree_of_unit_square_is_three() {
    let (len, _) = spanning_tree(&[(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]);
    assert!((len - 3.0).abs() < 1e-12, "len {len}");
}

#[test]
fn tree_spans_all() {
    let mut rng = SplitMix64::new(5);
    let pts = settle(200, 1.0, &mut rng);
    let (_, adj) = spanning_tree(&pts);
    let edges: usize = adj.iter().map(Vec::len).sum::<usize>() / 2;
    assert_eq!(edges, 199);
    let mut seen = vec![false; 200];
    let mut stack = vec![0];
    seen[0] = true;
    while let Some(u) = stack.pop() {
        for &(v, _) in &adj[u] {
            if !seen[v] {
                seen[v] = true;
                stack.push(v);
            }
        }
    }
    assert!(seen.iter().all(|&s| s));
}

#[test]
fn network_exponent_is_five_sixths() {
    let (net, _) = slopes(2.0 / 3.0);
    assert!((net - 5.0 / 6.0).abs() < 0.02, "network slope {net}");
}

#[test]
fn interaction_exponent_is_seven_sixths() {
    let (_, int) = slopes(2.0 / 3.0);
    assert!((int - 7.0 / 6.0).abs() < 0.03, "interaction slope {int}");
}

#[test]
fn constant_density_is_linear() {
    let (net, int) = slopes(1.0);
    assert!((net - 1.0).abs() < 0.02, "network slope {net}");
    assert!((int - 1.0).abs() < 0.03, "interaction slope {int}");
}

#[test]
fn single_agent_has_no_interactions() {
    let s = simulate(1, 2.0 / 3.0, 10.0, 1);
    assert_eq!(s.network, 0.0);
    assert_eq!(s.interactions, 0);
}

#[test]
#[should_panic(expected = "n must be > 0, got 0")]
fn zero_agents_panics() {
    simulate(0, 2.0 / 3.0, 10.0, 1);
}

#[test]
fn same_seed_same_city() {
    assert_eq!(simulate(300, 0.8, 10.0, 1), simulate(300, 0.8, 10.0, 1));
    assert_ne!(
        simulate(300, 0.8, 10.0, 1).interactions,
        simulate(300, 0.8, 10.0, 2).interactions
    );
}

#[test]
fn layout_has_n_minus_one_edges() {
    let l = layout(500, 0.8, 3);
    assert_eq!(l.points.len(), 500);
    assert_eq!(l.edges.len(), 499);
}

#[test]
fn layout_radius_matches_area() {
    let l = layout(500, 0.8, 3);
    assert!((std::f64::consts::PI * l.radius * l.radius - 500f64.powf(0.8)).abs() < 1e-9);
}

#[test]
fn walk_counts_equal_interactions() {
    let (n, alpha, budget, seed) = (300, 0.8, 10.0, 5);
    let l = layout(n, alpha, seed);
    let paths = walkers(&l, budget, seed);
    let steps: usize = paths.iter().map(|p| p.len() - 1).sum();
    // Same adjacency, same generator state: a fresh generator from the walk seed.
    let (_, adj) = spanning_tree(&l.points);
    let mut rng = SplitMix64::new(seed);
    assert_eq!(steps as u64, interactions(&adj, budget, &mut rng));
}
