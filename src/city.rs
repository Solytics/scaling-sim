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

/// Prim in O(n²): the tree edges (node, parent, length) in insertion order.
fn prim_edges(points: &[(f64, f64)]) -> Vec<(usize, usize, f64)> {
    let n = points.len();
    let mut edges = Vec::with_capacity(n.saturating_sub(1));
    if n == 0 {
        return edges;
    }
    let dist = |i: usize, j: usize| (points[i].0 - points[j].0).hypot(points[i].1 - points[j].1);
    let mut in_tree = vec![false; n];
    let mut best: Vec<(f64, usize)> = (0..n).map(|j| (dist(0, j), 0)).collect();
    in_tree[0] = true;
    for _ in 1..n {
        let (v, &(d, parent)) = best
            .iter()
            .enumerate()
            .filter(|&(j, _)| !in_tree[j])
            .min_by(|a, b| a.1.0.total_cmp(&b.1.0))
            .expect("a node outside the tree remains");
        in_tree[v] = true;
        edges.push((v, parent, d));
        for j in 0..n {
            if !in_tree[j] {
                let dj = dist(v, j);
                if dj < best[j].0 {
                    best[j] = (dj, v);
                }
            }
        }
    }
    edges
}

/// Adjacency list from edges in insertion order (the order walks draw neighbours in).
fn adjacency(n: usize, edges: &[(usize, usize, f64)]) -> Adjacency {
    let mut adj: Adjacency = vec![Vec::new(); n];
    for &(v, parent, d) in edges {
        adj[v].push((parent, d));
        adj[parent].push((v, d));
    }
    adj
}

/// Euclidean minimum spanning tree by Prim in O(n²): (total length, adjacency list).
pub fn spanning_tree(points: &[(f64, f64)]) -> (f64, Adjacency) {
    let edges = prim_edges(points);
    // Summed in insertion order, as before.
    let total = edges.iter().fold(0.0, |t, e| t + e.2);
    (total, adjacency(points.len(), &edges))
}

/// A city for display: points, road edges and the disc radius.
#[derive(Debug, Clone, PartialEq)]
pub struct Layout {
    pub points: Vec<(f64, f64)>,
    pub edges: Vec<(usize, usize)>,
    pub radius: f64,
}

/// Settles `n` agents and builds the roads from one generator, as `simulate` does.
pub fn layout(n: usize, alpha: f64, seed: u64) -> Layout {
    let mut rng = SplitMix64::new(seed);
    let points = settle(n, alpha, &mut rng);
    let edges = prim_edges(&points).into_iter().map(|(v, p, _)| (v, p)).collect();
    Layout { points, edges, radius: ((n as f64).powf(alpha) / PI).sqrt() }
}

/// The node path every agent with a road walks, with the rules and generator use of
/// `interactions`: the steps over all paths equal its count for the same seed.
pub fn walkers(layout: &Layout, budget: f64, seed: u64) -> Vec<Vec<usize>> {
    let len = |i: usize, j: usize| {
        (layout.points[i].0 - layout.points[j].0).hypot(layout.points[i].1 - layout.points[j].1)
    };
    let edges: Vec<_> = layout.edges.iter().map(|&(v, p)| (v, p, len(v, p))).collect();
    let adj = adjacency(layout.points.len(), &edges);
    let mut rng = SplitMix64::new(seed);
    (0..adj.len())
        .filter(|&i| !adj[i].is_empty())
        .map(|start| {
            let (mut cur, mut walked) = (start, 0.0);
            let mut path = vec![start];
            while walked < budget {
                let (next, l) = adj[cur][rng.next_index(adj[cur].len())];
                walked += l;
                cur = next;
                path.push(cur);
            }
            path
        })
        .collect()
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
