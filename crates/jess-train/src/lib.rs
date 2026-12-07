//! Dataset generation, training and evaluation for jess.

pub mod eval;
pub mod rng;
pub mod train;
pub mod tpl;

use jess::Row;
use std::path::Path;

/// Read JSONL rows (blank lines and `//` comment lines skipped).
pub fn read_rows(path: &Path) -> Result<Vec<Row>, String> {
    let text = std::fs::read_to_string(path).map_err(|e| format!("{}: {e}", path.display()))?;
    let mut out = Vec::new();
    for (i, l) in text.lines().enumerate() {
        let l = l.trim();
        if l.is_empty() || l.starts_with("//") {
            continue;
        }
        out.push(serde_json::from_str(l).map_err(|e| format!("{}:{}: {e}", path.display(), i + 1))?);
    }
    Ok(out)
}

/// All `*.jsonl` files in a directory, sorted.
pub fn read_dir_rows(dir: &Path) -> Result<Vec<Row>, String> {
    let mut files: Vec<_> = std::fs::read_dir(dir)
        .map_err(|e| format!("{}: {e}", dir.display()))?
        .flatten()
        .map(|e| e.path())
        .filter(|p| p.extension().and_then(|x| x.to_str()) == Some("jsonl"))
        .collect();
    files.sort();
    let mut out = Vec::new();
    for f in files {
        out.extend(read_rows(&f)?);
    }
    Ok(out)
}
