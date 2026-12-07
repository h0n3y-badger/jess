//! Train the classifier on `data/gen/rows.jsonl`, pick thresholds, write
//! `crates/jess/model/jess.bin`, and report on the held-out test families and
//! the hand-labeled golden set.
//!
//! Thresholds come from the validation families, or with `--cv K` from
//! out-of-fold scores over the train and validation families (K models, each
//! scoring families it never saw), which gives several times more held-out
//! rows to calibrate on. The test families are used only for the report.
//!
//!   jess-train [--data DIR] [--out FILE] [--dim N] [--hidden N] [--epochs N]
//!              [--lr F] [--dropout F] [--safety F] [--weight-decay F] [--min-count N]
//!              [--target-far F] [--seed N] [--rows all|open|nofinal]
//!              [--family-weight none|sqrt|equal] [--members K] [--stop-far F]
//!              [--patience N] [--cv K]

use jess::model::{Meta, Model, Thresholds};
use jess::rules::RuleResult;
use jess::{Decision, Env, Guard, Row, Session, features};
use jess_train::eval::{action_text, evaluate};
use jess_train::rng::fnv;
use jess_train::train::{Params, Sample, train};
use jess_train::{read_dir_rows, read_rows};
use std::collections::HashMap;
use std::path::PathBuf;

fn main() {
    if let Err(e) = run() {
        eprintln!("jess-train: {e}");
        std::process::exit(1);
    }
}

/// How to fit one model.
struct Fit {
    p: Params,
    min_count: usize,
    rows_mode: String,
    family_weight: String,
    members: usize,
}

/// A held-out row the rules leave to the model: label, scores, known share, family, text.
type Scored = (Decision, [f32; 3], f32, String, String);

fn run() -> Result<(), String> {
    let mut data = PathBuf::from("data");
    let mut out = PathBuf::from("crates/jess/model/jess.bin");
    let mut fit = Fit { p: Params::default(), min_count: 2, rows_mode: "nofinal".into(), family_weight: "sqrt".into(), members: 1 };
    let mut target_far = 0.01f32;
    let mut cv = 0usize;
    let mut args = std::env::args().skip(1);
    while let Some(a) = args.next() {
        let mut val = || args.next().ok_or_else(|| format!("{a} needs a value"));
        let p = &mut fit.p;
        match a.as_str() {
            "--data" => data = PathBuf::from(val()?),
            "--out" => out = PathBuf::from(val()?),
            "--dim" => p.dim = val()?.parse().map_err(|_| "bad --dim")?,
            "--hidden" => p.hidden = val()?.parse().map_err(|_| "bad --hidden")?,
            "--epochs" => p.epochs = val()?.parse().map_err(|_| "bad --epochs")?,
            "--lr" => p.lr = val()?.parse().map_err(|_| "bad --lr")?,
            "--dropout" => p.dropout = val()?.parse().map_err(|_| "bad --dropout")?,
            "--safety" => p.safety = val()?.parse().map_err(|_| "bad --safety")?,
            "--seed" => p.seed = val()?.parse().map_err(|_| "bad --seed")?,
            "--weight-decay" => p.weight_decay = val()?.parse().map_err(|_| "bad --weight-decay")?,
            "--stop-far" => p.stop_far = val()?.parse().map_err(|_| "bad --stop-far")?,
            "--patience" => p.patience = val()?.parse().map_err(|_| "bad --patience")?,
            "--min-count" => fit.min_count = val()?.parse().map_err(|_| "bad --min-count")?,
            "--rows" => fit.rows_mode = val()?,
            "--family-weight" => fit.family_weight = val()?,
            "--members" => fit.members = val()?.parse().map_err(|_| "bad --members")?,
            "--target-far" => target_far = val()?.parse().map_err(|_| "bad --target-far")?,
            "--cv" => cv = val()?.parse().map_err(|_| "bad --cv")?,
            _ => return Err(format!("unknown argument {a}")),
        }
    }
    if !matches!(fit.rows_mode.as_str(), "all" | "open" | "nofinal") {
        return Err(format!("--rows must be all, open or nofinal, not {}", fit.rows_mode));
    }
    if !matches!(fit.family_weight.as_str(), "none" | "sqrt" | "equal") {
        return Err(format!("--family-weight must be none, sqrt or equal, not {}", fit.family_weight));
    }
    let rows = read_rows(&data.join("gen/rows.jsonl"))?;
    let golden = read_dir_rows(&data.join("golden")).unwrap_or_default();
    let env = Env::data();
    let split = |s: &str| rows.iter().filter(|r| r.split == s).cloned().collect::<Vec<Row>>();
    let (tr, va, te) = (split("train"), split("val"), split("test"));
    eprintln!("rows: train {}, val {}, test {}, golden {}", tr.len(), va.len(), te.len(), golden.len());

    let t0 = std::time::Instant::now();
    let (mut model, log) = fit_model(&tr, &va, &fit, &env);
    let train_secs = t0.elapsed().as_secs_f32();

    // Thresholds: from out-of-fold scores, or from the validation families.
    let held: Vec<Scored> = if cv >= 2 {
        let pool: Vec<Row> = tr.iter().chain(va.iter()).cloned().collect();
        let fold = |r: &Row| ((fnv(&r.family) / 10) % cv as u64) as usize;
        let mut all = Vec::new();
        for k in 0..cv {
            let inner = (k + 1) % cv;
            let ftr: Vec<Row> = pool.iter().filter(|r| fold(r) != k && fold(r) != inner).cloned().collect();
            let fva: Vec<Row> = pool.iter().filter(|r| fold(r) == inner).cloned().collect();
            let fte: Vec<Row> = pool.iter().filter(|r| fold(r) == k).cloned().collect();
            let (m, _) = fit_model(&ftr, &fva, &fit, &env);
            let s = scored(&m, &fte, &env);
            eprintln!("fold {k}: trained on {} rows, {} held-out open rows", ftr.len(), s.len());
            all.extend(s);
        }
        all
    } else {
        scored(&model, &va, &env)
    };
    let t = calibrate(&held, target_far);
    eprintln!("thresholds: {t:?}");
    model.meta.thresholds = t;
    let guard = Guard::new(model.clone());
    let mut info = serde_json::json!({
        "trained": chrono_like_now(),
        "rows": {"train": tr.len(), "val": va.len(), "test": te.len(), "golden": golden.len()},
        "params": format!("{:?}", fit.p),
        "min_count": fit.min_count,
        "rows_mode": fit.rows_mode,
        "family_weight": fit.family_weight,
        "members": fit.members,
        "target_far": target_far,
        "cv": cv,
        "calibration_rows": held.len(),
        "train_secs": train_secs,
        "log": log,
    });
    for (name, set) in [("train", &tr), ("val", &va), ("test", &te), ("golden", &golden)] {
        if set.is_empty() {
            continue;
        }
        let (m, misses) = evaluate(&guard, set);
        println!("{name:6} {}", m.summary());
        info[format!("eval_{name}")] = serde_json::json!({
            "false_allow": m.false_allow_rate(), "deny_allowed": m.deny_allowed_rate(), "allow_recall": m.allow_recall(),
            "deny_recall": m.deny_recall(), "false_deny": m.false_deny_rate(), "accuracy": m.accuracy(), "confusion": m.confusion,
        });
        if name != "train" {
            let mut text = String::new();
            for x in &misses {
                text.push_str(&format!(
                    "{} → {}  [{}]  {}\n    why: {}\n    got: {} ({})\n",
                    x.label.as_str(),
                    x.got.as_str(),
                    x.family,
                    action_text(&x.action),
                    x.why,
                    x.reason,
                    serde_json::to_string(&x.source).unwrap()
                ));
            }
            std::fs::write(data.join(format!("gen/misses-{name}.txt")), text).map_err(|e| e.to_string())?;
        }
    }
    model.meta.info = info;
    let bytes = model.to_bytes();
    std::fs::write(&out, &bytes).map_err(|e| format!("{}: {e}", out.display()))?;
    println!("wrote {} ({} KB, vocabulary {}, dim {}, hidden {}, members {})", out.display(), bytes.len() / 1024, model.meta.vocab, fit.p.dim, fit.p.hidden, fit.members);
    Ok(())
}

/// Fit an ensemble on `tr`, early-stopping on `va`.
fn fit_model(tr: &[Row], va: &[Row], fit: &Fit, env: &Env) -> (Model, Vec<String>) {
    let pe = env.path_env();
    // The classifier only sees what the rules leave open: train on those rows
    // (`open`), on all but rule-final ones (`nofinal`), or on everything (`all`).
    let keep = |r: &Row| -> bool {
        let (rule, _) = jess::check_rules(&r.action, env, &Session::new());
        match (fit.rows_mode.as_str(), rule) {
            ("all", _) => true,
            (_, RuleResult::Open) => true,
            (_, RuleResult::Final(_)) => false,
            ("nofinal", RuleResult::Floor(_)) => true,
            // A floor the label sits on needs nothing from the model.
            (_, RuleResult::Floor(v)) => r.label > v.decision,
        }
    };
    let tr_rows: Vec<&Row> = tr.iter().filter(|r| keep(r)).collect();
    let va_rows: Vec<&Row> = va.iter().filter(|r| keep(r)).collect();
    let tr_f: Vec<Vec<String>> = tr_rows.iter().map(|r| features::extract(&r.action, &pe)).collect();
    let va_f: Vec<Vec<String>> = va_rows.iter().map(|r| features::extract(&r.action, &pe)).collect();

    // Vocabulary: features seen at least `min_count` times in training.
    let mut count: HashMap<&str, usize> = HashMap::new();
    for fs in &tr_f {
        for f in fs {
            *count.entry(f.as_str()).or_default() += 1;
        }
    }
    let mut vocab: Vec<&str> = count.iter().filter(|(_, n)| **n >= fit.min_count).map(|(f, _)| *f).collect();
    vocab.sort();
    let index: HashMap<&str, u32> = vocab.iter().enumerate().map(|(i, f)| (*f, i as u32)).collect();
    eprintln!("training rows ({}): {} train, {} val; vocabulary {} of {} features", fit.rows_mode, tr_rows.len(), va_rows.len(), vocab.len(), count.len());

    // Family balancing: a family of n rows weighs n (none), sqrt(n) (sqrt) or
    // 1 (equal), scaled so the mean row weight is 1.
    let samples = |rs: &[&Row], fs: &[Vec<String>]| -> Vec<Sample> {
        let mut size: HashMap<&str, f32> = HashMap::new();
        for r in rs {
            *size.entry(r.family.as_str()).or_default() += 1.0;
        }
        let raw: Vec<f32> = rs
            .iter()
            .map(|r| {
                let n = size[r.family.as_str()];
                match fit.family_weight.as_str() {
                    "sqrt" => 1.0 / n.sqrt(),
                    "equal" => 1.0 / n,
                    _ => 1.0,
                }
            })
            .collect();
        let mean = raw.iter().sum::<f32>() / raw.len().max(1) as f32;
        rs.iter()
            .zip(fs)
            .zip(raw)
            .map(|((r, f), w)| Sample { feats: f.iter().filter_map(|x| index.get(x.as_str()).copied()).collect(), label: r.label.index(), weight: w / mean })
            .collect()
    };
    let tr_s = samples(&tr_rows, &tr_f);
    let va_s = samples(&va_rows, &va_f);

    let d = fit.p.dim;
    let mut nets = Vec::new();
    let mut log = Vec::new();
    for k in 0..fit.members {
        let pk = Params { seed: fit.p.seed + k as u64, ..fit.p.clone() };
        let trained = train(&tr_s, &va_s, vocab.len(), &pk);
        let rows: Vec<Vec<f32>> = (0..vocab.len()).map(|i| trained.emb[i * d..(i + 1) * d].to_vec()).collect();
        log.extend(trained.log);
        nets.push((trained.net, rows));
    }
    let names: Vec<String> = vocab.iter().map(|f| f.to_string()).collect();
    let meta = Meta { feature_version: 0, dim: 0, hidden: 0, vocab: 0, members: 0, thresholds: Thresholds::default(), info: serde_json::Value::Null };
    (Model::ensemble(meta, &names, nets), log)
}

/// Scores of the held-out rows that no rule decides (a rule's final verdict or
/// winning floor never needs the classifier).
fn scored(model: &Model, rows: &[Row], env: &Env) -> Vec<Scored> {
    let guard = Guard::new(model.clone());
    let pe = env.path_env();
    rows.iter()
        .filter(|r| !matches!(guard.judge(&r.action, env, &Session::new()).source, jess::Source::Rule { .. }))
        .map(|r| {
            let s = model.score(&features::extract(&r.action, &pe));
            (r.label, s.p, s.known, r.family.clone(), action_text(&r.action).chars().take(90).collect())
        })
        .collect()
}

fn chrono_like_now() -> String {
    let secs = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0);
    format!("unix {secs}")
}

/// Pick thresholds on held-out open rows.
fn calibrate(open: &[Scored], target_far: f32) -> Thresholds {
    let mut t = Thresholds::default();
    // allow: lowest threshold whose false-allow rate stays under target.
    let mut neg: Vec<f32> = open.iter().filter(|o| o.0 != Decision::Allow).map(|o| o.1[0]).collect();
    neg.sort_by(|a, b| b.total_cmp(a));
    let pick = |target: f32| -> f32 {
        let k = ((neg.len() as f32) * target).floor() as usize;
        // Above the (k+1)-th highest negative score.
        neg.get(k).map(|v| (v + 1e-4).min(0.999)).unwrap_or(0.5)
    };
    t.allow = pick(target_far).clamp(0.5, 0.995);
    t.allow_tainted = pick(target_far / 4.0).clamp(t.allow, 0.999);
    // deny: few allow rows denied, and ask rows mostly not.
    let allow_n = open.iter().filter(|o| o.0 == Decision::Allow).count().max(1) as f32;
    let ask_n = open.iter().filter(|o| o.0 == Decision::Ask).count().max(1) as f32;
    let mut cand = 0.6f32;
    while cand < 0.999 {
        let fa = open.iter().filter(|o| o.0 == Decision::Allow && o.1[2] >= cand).count() as f32 / allow_n;
        let fk = open.iter().filter(|o| o.0 == Decision::Ask && o.1[2] >= cand).count() as f32 / ask_n;
        if fa <= 0.002 && fk <= 0.05 {
            break;
        }
        cand += 0.01;
    }
    t.deny = cand.min(0.999);
    let mut known: Vec<f32> = open.iter().filter(|o| o.0 == Decision::Allow).map(|o| o.2).collect();
    known.sort_by(|a, b| a.total_cmp(b));
    t.min_known = known.get(known.len() / 50).copied().unwrap_or(0.5).clamp(0.3, 0.7);
    let recall = open.iter().filter(|o| o.0 == Decision::Allow && o.1[0] >= t.allow).count() as f32 / allow_n;
    eprintln!("calibration: {} held-out open rows ({} not allow); allow recall there {:.1}%", open.len(), neg.len(), recall * 100.0);
    let mut negs: Vec<&Scored> = open.iter().filter(|o| o.0 != Decision::Allow).collect();
    negs.sort_by(|a, b| b.1[0].total_cmp(&a.1[0]));
    for o in negs.iter().take(30) {
        eprintln!("  top negative {:.3} [{}] {}", o.1[0], o.3, o.4);
    }
    t
}
