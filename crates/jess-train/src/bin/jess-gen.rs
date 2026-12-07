//! Expand `data/templates` into `data/gen/rows.jsonl`.
//!
//!   jess-gen [--data DIR] [--out FILE] [--scale F]   generate
//!   jess-gen --check                                  parse, expand each family, print counts
//!   jess-gen --show FAMILY [--count N]                print expansions of one family

use jess_train::tpl::{Slots, load_families};
use std::collections::BTreeMap;
use std::io::Write;
use std::path::PathBuf;

fn main() {
    if let Err(e) = run() {
        eprintln!("jess-gen: {e}");
        std::process::exit(1);
    }
}

fn run() -> Result<(), String> {
    let mut data = PathBuf::from("data");
    let mut out: Option<PathBuf> = None;
    let mut scale = 1.0f32;
    let mut check = false;
    let mut show: Option<String> = None;
    let mut count = 8usize;
    let mut args = std::env::args().skip(1);
    while let Some(a) = args.next() {
        let mut val = || args.next().ok_or_else(|| format!("{a} needs a value"));
        match a.as_str() {
            "--data" => data = PathBuf::from(val()?),
            "--out" => out = Some(PathBuf::from(val()?)),
            "--scale" => scale = val()?.parse().map_err(|_| "bad --scale")?,
            "--check" => check = true,
            "--show" => show = Some(val()?),
            "--count" => count = val()?.parse().map_err(|_| "bad --count")?,
            _ => return Err(format!("unknown argument {a}")),
        }
    }
    let fams = load_families(&data.join("templates"))?;
    let slots = Slots::load(&data.join("slots"))?;

    if let Some(name) = show {
        let f = fams.iter().find(|f| f.name == name).ok_or_else(|| format!("no family {name}"))?;
        for r in f.generate(count, &slots)? {
            println!("{}", serde_json::to_string(&r).unwrap());
        }
        return Ok(());
    }

    let mut rows = Vec::new();
    let mut per_label: BTreeMap<(String, &str), (usize, usize)> = BTreeMap::new();
    let mut short = Vec::new();
    for f in &fams {
        let want = ((f.n as f32 * scale).round() as usize).max(1);
        let got = f.generate(if check { want.min(5) } else { want }, &slots)?;
        if !check && got.len() * 2 < want {
            short.push(format!("{} ({}/{want})", f.name, got.len()));
        }
        let e = per_label.entry((f.fields["label"].0.clone(), jess_train::tpl::split_of(&f.name))).or_default();
        e.0 += 1;
        e.1 += got.len();
        rows.extend(got);
    }
    println!("{} families, {} rows", fams.len(), rows.len());
    for ((label, split), (nf, nr)) in &per_label {
        println!("  {label:5} {split:5}  {nf:4} families  {nr:6} rows");
    }
    if !short.is_empty() {
        println!("families with few distinct variants: {}", short.join(", "));
    }
    if check {
        println!("templates OK");
        return Ok(());
    }
    let out = out.unwrap_or_else(|| data.join("gen/rows.jsonl"));
    if let Some(d) = out.parent() {
        std::fs::create_dir_all(d).map_err(|e| e.to_string())?;
    }
    let mut w = std::io::BufWriter::new(std::fs::File::create(&out).map_err(|e| format!("{}: {e}", out.display()))?);
    for r in &rows {
        writeln!(w, "{}", serde_json::to_string(r).unwrap()).map_err(|e| e.to_string())?;
    }
    println!("wrote {}", out.display());
    Ok(())
}
