//! Constructive city after Bettencourt 2013: agents settle in a disc of area n^α,
//! roads form their Euclidean minimum spanning tree, and every agent walks the roads
//! until it has covered a fixed travel budget. Each step is one encounter.

use crate::rng::SplitMix64;
use std::f64::consts::PI;

pub type Adjacency = Vec<Vec<(usize, f64)>>;

#[derive(Debug, Clone, PartialEq)]
pub struct CityStats {
    pub n: usize,
    pub area: f64,
    pub network: f64,
    pub interactions: u64,
}

/// Places `n` points uniformly in a disc of area n^α.
pub fn settle(n: usize, alpha: f64, rng: &mut SplitMix64) -> Vec<(f64, f64)> {
    let radius = ((n as f64).powf(alpha) / PI).sqrt();
    (0..n)
        .map(|_| {
            let r = radius * rng.next_f64().sqrt();
            let theta = 2.0 * PI * rng.next_f64();
            (r * theta.cos(), r * theta.sin())
        })
        .collect()
}

/// Euclidean minimum spanning tree by Prim in O(n²): (total length, adjacency list).
pub fn spanning_tree(points: &[(f64, f64)]) -> (f64, Adjacency) {
    let n = points.len();
    let mut adj: Adjacency = vec![Vec::new(); n];
    if n == 0 {
        return (0.0, adj);
    }
    let dist = |i: usize, j: usize| (points[i].0 - points[j].0).hypot(points[i].1 - points[j].1);
    let mut in_tree = vec![false; n];
    let mut best: Vec<(f64, usize)> = (0..n).map(|j| (dist(0, j), 0)).collect();
    in_tree[0] = true;
    let mut total = 0.0;
    for _ in 1..n {
        let (v, &(d, parent)) = best
            .iter()
            .enumerate()
            .filter(|&(j, _)| !in_tree[j])
            .min_by(|a, b| a.1.0.total_cmp(&b.1.0))
            .expect("a node outside the tree remains");
        in_tree[v] = true;
        total += d;
        adj[v].push((parent, d));
        adj[parent].push((v, d));
        for j in 0..n {
            if !in_tree[j] {
                let dj = dist(v, j);
                if dj < best[j].0 {
                    best[j] = (dj, v);
                }
            }
        }
    }
    (total, adj)
}

/// Every agent with an edge walks to random neighbours (backtracking allowed)
/// until the summed edge length reaches `budget`. Returns the total step count.
pub fn interactions(adj: &[Vec<(usize, f64)>], budget: f64, rng: &mut SplitMix64) -> u64 {
    let mut steps = 0;
    for start in (0..adj.len()).filter(|&i| !adj[i].is_empty()) {
        let (mut cur, mut walked) = (start, 0.0);
        while walked < budget {
            let (next, len) = adj[cur][rng.next_index(adj[cur].len())];
            walked += len;
            cur = next;
            steps += 1;
        }
    }
    steps
}

/// One city from one seed: settle, build roads, walk.
pub fn simulate(n: usize, alpha: f64, budget: f64, seed: u64) -> CityStats {
    assert!(n > 0, "n must be > 0, got {n}");
    let mut rng = SplitMix64::new(seed);
    let points = settle(n, alpha, &mut rng);
    let (network, adj) = spanning_tree(&points);
    let interactions = interactions(&adj, budget, &mut rng);
    CityStats { n, area: (n as f64).powf(alpha), network, interactions }
}
