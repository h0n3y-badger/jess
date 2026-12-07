//! Training: Adam (lazy for the embedding rows), feature dropout, class
//! weights that lean toward the safe classes, a fixed epoch budget with cosine
//! learning-rate decay (or, with patience > 0, early stopping on validation
//! allow recall).

use crate::rng::Rng;
use jess::model::Net;
use std::collections::HashMap;

pub struct Sample {
    pub feats: Vec<u32>,
    pub label: usize,
    /// Loss weight (family balancing); 1.0 by default.
    pub weight: f32,
}

#[derive(Debug, Clone)]
pub struct Params {
    pub dim: usize,
    pub hidden: usize,
    pub epochs: usize,
    pub batch: usize,
    pub lr: f32,
    pub dropout: f32,
    /// Extra weight on ask and deny examples.
    pub safety: f32,
    pub patience: usize,
    pub seed: u64,
    pub weight_decay: f32,
    /// Early stopping: pick the epoch with the best allow recall at this
    /// false-allow rate on held-out rows (0 = lowest held-out loss).
    pub stop_far: f32,
}

impl Default for Params {
    fn default() -> Self {
        Params { dim: 16, hidden: 32, epochs: 8, batch: 32, lr: 0.003, dropout: 0.15, safety: 1.5, patience: 0, seed: 7, weight_decay: 1e-5, stop_far: 0.01 }
    }
}

struct Adam {
    m: Vec<f32>,
    v: Vec<f32>,
}

impl Adam {
    fn new(n: usize) -> Adam {
        Adam { m: vec![0.0; n], v: vec![0.0; n] }
    }
    fn step(&mut self, w: &mut [f32], g: &[f32], lr: f32, t: i32, wd: f32) {
        let (b1, b2) = (0.9f32, 0.999f32);
        let c1 = 1.0 - b1.powi(t);
        let c2 = 1.0 - b2.powi(t);
        for i in 0..w.len() {
            let gi = g[i] + wd * w[i];
            self.m[i] = b1 * self.m[i] + (1.0 - b1) * gi;
            self.v[i] = b2 * self.v[i] + (1.0 - b2) * gi * gi;
            w[i] -= lr * (self.m[i] / c1) / ((self.v[i] / c2).sqrt() + 1e-8);
        }
    }
}

pub struct Trained {
    pub net: Net,
    pub emb: Vec<f32>,
    pub log: Vec<String>,
}

fn forward<'a>(net: &Net, emb: &'a [f32], feats: &[u32]) -> (jess::model::Pass, Vec<&'a [f32]>) {
    let d = net.dim;
    let rows: Vec<&[f32]> = feats.iter().map(|&i| &emb[i as usize * d..(i as usize + 1) * d]).collect();
    (net.forward(&rows), rows)
}

pub fn loss(net: &Net, emb: &[f32], data: &[Sample], w: &[f32; 3]) -> f32 {
    let mut l = 0.0;
    let mut n = 0.0;
    for s in data {
        let (p, _) = forward(net, emb, &s.feats);
        l += -p.p[s.label].max(1e-7).ln() * w[s.label] * s.weight;
        n += w[s.label] * s.weight;
    }
    l / n.max(1.0)
}

pub fn class_weights(data: &[Sample], safety: f32) -> [f32; 3] {
    let mut n = [0f32; 3];
    for s in data {
        n[s.label] += s.weight;
    }
    let total: f32 = n.iter().sum();
    let mut w = [0f32; 3];
    for c in 0..3 {
        w[c] = if n[c] > 0.0 { (total / (3.0 * n[c])).sqrt() } else { 0.0 };
        if c > 0 {
            w[c] *= safety;
        }
    }
    w
}

pub fn train(train: &[Sample], val: &[Sample], vocab: usize, p: &Params) -> Trained {
    let (d, h) = (p.dim, p.hidden);
    let mut rng = Rng::new(p.seed);
    let mut emb: Vec<f32> = (0..vocab * d).map(|_| rng.normal() * 0.1).collect();
    let mut net = Net::new(d, h);
    let s1 = (2.0 / (2 * d) as f32).sqrt();
    for w in &mut net.w1 {
        *w = rng.normal() * s1;
    }
    let s2 = (1.0 / h as f32).sqrt();
    for w in &mut net.w2 {
        *w = rng.normal() * s2;
    }
    let cw = class_weights(train, p.safety);
    let mut ad_w1 = Adam::new(net.w1.len());
    let mut ad_b1 = Adam::new(h);
    let mut ad_w2 = Adam::new(net.w2.len());
    let mut ad_b2 = Adam::new(3);
    let mut ad_e = Adam::new(emb.len());
    let mut order: Vec<usize> = (0..train.len()).collect();
    let mut t = 0i32;
    let mut best = (f32::INFINITY, net.clone(), emb.clone(), 0usize);
    let mut log = vec![format!("class weights {cw:?}")];
    for epoch in 0..p.epochs {
        rng.shuffle(&mut order);
        // Fixed budget (patience 0): cosine decay to zero, keep the last epoch.
        // Otherwise a gentle linear decay and early stopping.
        let lr = if p.patience == 0 { p.lr * 0.5 * (1.0 + (std::f32::consts::PI * epoch as f32 / p.epochs as f32).cos()) } else { p.lr * (1.0 - 0.5 * epoch as f32 / p.epochs as f32) };
        let mut train_loss = 0.0;
        for chunk in order.chunks(p.batch) {
            t += 1;
            let mut g_w1 = vec![0f32; net.w1.len()];
            let mut g_b1 = vec![0f32; h];
            let mut g_w2 = vec![0f32; net.w2.len()];
            let mut g_b2 = vec![0f32; 3];
            let mut g_e: HashMap<u32, Vec<f32>> = HashMap::new();
            for &si in chunk {
                let s = &train[si];
                let mut feats: Vec<u32> = s.feats.iter().copied().filter(|_| rng.f32() >= p.dropout).collect();
                if feats.is_empty() {
                    feats = s.feats.clone();
                }
                if feats.is_empty() {
                    continue;
                }
                let (pass, _) = forward(&net, &emb, &feats);
                let wt = cw[s.label] * s.weight / chunk.len() as f32;
                train_loss += -pass.p[s.label].max(1e-7).ln() * cw[s.label] * s.weight;
                let mut dl = [0f32; 3];
                for c in 0..3 {
                    dl[c] = (pass.p[c] - if c == s.label { 1.0 } else { 0.0 }) * wt;
                }
                let mut dh = vec![0f32; h];
                for c in 0..3 {
                    g_b2[c] += dl[c];
                    for j in 0..h {
                        g_w2[c * h + j] += dl[c] * pass.h[j];
                        dh[j] += net.w2[c * h + j] * dl[c];
                    }
                }
                let mut dx = vec![0f32; 2 * d];
                for j in 0..h {
                    if pass.h[j] <= 0.0 {
                        continue;
                    }
                    g_b1[j] += dh[j];
                    let row = &net.w1[j * 2 * d..(j + 1) * 2 * d];
                    for k in 0..2 * d {
                        g_w1[j * 2 * d + k] += dh[j] * pass.x[k];
                        dx[k] += row[k] * dh[j];
                    }
                }
                let n = feats.len() as f32;
                for &f in &feats {
                    let g = g_e.entry(f).or_insert_with(|| vec![0.0; d]);
                    for k in 0..d {
                        g[k] += dx[k] / n;
                    }
                }
                for k in 0..d {
                    let f = feats[pass.argmax[k]];
                    g_e.get_mut(&f).unwrap()[k] += dx[d + k];
                }
            }
            ad_w1.step(&mut net.w1, &g_w1, lr, t, p.weight_decay);
            ad_b1.step(&mut net.b1, &g_b1, lr, t, 0.0);
            ad_w2.step(&mut net.w2, &g_w2, lr, t, p.weight_decay);
            ad_b2.step(&mut net.b2, &g_b2, lr, t, 0.0);
            // Lazy Adam on the rows that got a gradient.
            let (b1, b2) = (0.9f32, 0.999f32);
            let (c1, c2) = (1.0 - b1.powi(t), 1.0 - b2.powi(t));
            for (f, g) in g_e {
                let base = f as usize * d;
                for k in 0..d {
                    let i = base + k;
                    ad_e.m[i] = b1 * ad_e.m[i] + (1.0 - b1) * g[k];
                    ad_e.v[i] = b2 * ad_e.v[i] + (1.0 - b2) * g[k] * g[k];
                    emb[i] -= lr * (ad_e.m[i] / c1) / ((ad_e.v[i] / c2).sqrt() + 1e-8);
                }
            }
        }
        let held = if val.is_empty() { train } else { val };
        let vl = loss(&net, &emb, held, &cw);
        let rec = allow_recall_at(&net, &emb, held, p.stop_far);
        let line = format!("epoch {:2}  train loss {:.4}  val loss {:.4}  val allow-recall@{:.1}% {:.3}", epoch + 1, train_loss / train.len() as f32, vl, p.stop_far * 100.0, rec);
        eprintln!("{line}");
        log.push(line);
        // Lower is better: loss, or the share of allow rows missed at the target false-allow rate.
        let score = if p.stop_far > 0.0 { 1.0 - rec + vl * 1e-3 } else { vl };
        if p.patience == 0 || score < best.0 {
            best = (score, net.clone(), emb.clone(), epoch);
        } else if epoch - best.3 >= p.patience {
            log.push(format!("early stop; best epoch {}", best.3 + 1));
            eprintln!("early stop; best epoch {}", best.3 + 1);
            break;
        }
    }
    Trained { net: best.1, emb: best.2, log }
}

/// Share of allow rows whose p(allow) beats every non-allow row but a
/// `far` fraction of them.
pub fn allow_recall_at(net: &Net, emb: &[f32], data: &[Sample], far: f32) -> f32 {
    let mut pos = Vec::new();
    let mut neg = Vec::new();
    for s in data {
        let (p, _) = forward(net, emb, &s.feats);
        if s.label == 0 { pos.push(p.p[0]) } else { neg.push(p.p[0]) }
    }
    if pos.is_empty() {
        return 0.0;
    }
    neg.sort_by(|a, b| b.total_cmp(a));
    let k = (neg.len() as f32 * far).floor() as usize;
    let t = neg.get(k).copied().unwrap_or(0.0);
    pos.iter().filter(|&&p| p > t).count() as f32 / pos.len() as f32
}
