//! Command-line access to the guard.
//!
//!   jess check [--tainted] [--model FILE] [--explain] -- <shell command>
//!   jess json  [--tainted] [--model FILE]     actions as JSON lines on stdin (labels.md format; label optional)
//!   jess eval  [--model FILE] <file.jsonl|dir>  labeled rows → metrics and misses
//!   jess features -- <shell command>          the classifier's features
//!
//! Paths in commands are judged as in the training data: home /home/dev,
//! workspace (and cwd) /home/dev/work/app.

use jess::{Action, Env, Guard, Model, Session, features};
use jess_train::eval::{action_text, evaluate};
use std::io::BufRead;
use std::path::PathBuf;

fn main() {
    if let Err(e) = run() {
        eprintln!("jess: {e}");
        std::process::exit(1);
    }
}

fn run() -> Result<(), String> {
    let mut args: Vec<String> = std::env::args().skip(1).collect();
    if args.is_empty() {
        return Err("usage: jess check|json|eval|features ... (see source header)".into());
    }
    let cmd = args.remove(0);
    let mut model_path: Option<PathBuf> = None;
    let mut tainted = false;
    let mut explain = false;
    let mut rest = Vec::new();
    let mut i = 0;
    while i < args.len() {
        match args[i].as_str() {
            "--model" => {
                model_path = args.get(i + 1).map(PathBuf::from);
                i += 2;
            }
            "--tainted" => {
                tainted = true;
                i += 1;
            }
            "--explain" => {
                explain = true;
                i += 1;
            }
            "--" => {
                rest.extend(args[i + 1..].iter().cloned());
                break;
            }
            _ => {
                rest.push(args[i].clone());
                i += 1;
            }
        }
    }
    let guard = || -> Result<Guard, String> {
        match &model_path {
            Some(p) => Ok(Guard::new(Model::from_bytes(&std::fs::read(p).map_err(|e| format!("{}: {e}", p.display()))?)?)),
            None => Guard::embedded(),
        }
    };
    let env = Env::data();
    let session = || {
        let mut s = Session::new();
        if tainted {
            s.taint();
        }
        s
    };
    match cmd.as_str() {
        "check" => {
            let g = guard()?;
            let action = Action::RunShell { command: rest.join(" "), cwd: None };
            let v = g.judge(&action, &env, &session());
            println!("{}  {}", v.decision.as_str().to_uppercase(), v.reason);
            println!("  source: {}", serde_json::to_string(&v.source).unwrap());
            if explain {
                let f = features::extract(&action, &env.path_env());
                for (feat, w) in g.model.explain(&f, v.decision.index(), 8) {
                    println!("  {w:+.3}  {feat}");
                }
            }
        }
        "json" => {
            let g = guard()?;
            for line in std::io::stdin().lock().lines() {
                let line = line.map_err(|e| e.to_string())?;
                if line.trim().is_empty() {
                    continue;
                }
                let action: Action = serde_json::from_str(&line).map_err(|e| format!("{e}: {line}"))?;
                let v = g.judge(&action, &env, &session());
                println!("{}", serde_json::json!({"decision": v.decision, "reason": v.reason, "source": v.source, "action": action_text(&action)}));
            }
        }
        "eval" => {
            let g = guard()?;
            let path = PathBuf::from(rest.first().ok_or("eval needs a file or directory")?);
            let rows = if path.is_dir() { jess_train::read_dir_rows(&path)? } else { jess_train::read_rows(&path)? };
            let (m, misses) = evaluate(&g, &rows);
            println!("{}", m.summary());
            for x in misses {
                println!("{} → {}  {}\n    why: {}\n    got: {}", x.label.as_str(), x.got.as_str(), action_text(&x.action), x.why, x.reason);
            }
        }
        "rules" => {
            // The rules alone against labeled rows: where they are stricter than the label.
            let path = PathBuf::from(rest.first().ok_or("rules needs a file or directory")?);
            let rows = if path.is_dir() { jess_train::read_dir_rows(&path)? } else { jess_train::read_rows(&path)? };
            let (mut decided, mut stricter, mut looser) = (0, 0, 0);
            for r in &rows {
                let res = match &r.action {
                    Action::RunShell { command, cwd } => {
                        let mut env = env.clone();
                        if let Some(c) = cwd {
                            env.cwd = jess::paths::normalize(std::path::Path::new(c), &env.cwd);
                        }
                        let a = jess::analyze::analyze(command, &env.path_env());
                        jess::rules::shell(&a, command, &env, &Session::new())
                    }
                    other => jess::rules::file(other, &env),
                };
                let (v, kind) = match res {
                    jess::rules::RuleResult::Final(v) => (v, "final"),
                    jess::rules::RuleResult::Floor(v) => (v, "floor"),
                    jess::rules::RuleResult::Open => continue,
                };
                decided += 1;
                if v.decision > r.label || (kind == "final" && v.decision < r.label) {
                    if v.decision > r.label { stricter += 1 } else { looser += 1 }
                    println!("{} → {} ({kind})  {}\n    why: {}\n    rule: {} {}", r.label.as_str(), v.decision.as_str(), action_text(&r.action), r.why, serde_json::to_string(&v.source).unwrap(), v.reason);
                }
            }
            println!("{} rows, rules decided or floored {decided}; stricter than label {stricter}, final and looser {looser}", rows.len());
        }
        "features" => {
            let action = Action::RunShell { command: rest.join(" "), cwd: None };
            for f in features::extract(&action, &env.path_env()) {
                println!("{f}");
            }
        }
        other => return Err(format!("unknown command {other}")),
    }
    Ok(())
}
