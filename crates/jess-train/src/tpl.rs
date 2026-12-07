//! Template files (`data/templates/*.tpl`, syntax in `data/README.md`) and
//! their expansion into labeled rows.

use crate::rng::{Rng, fnv};
use jess::{Action, DATA_HOME, DATA_WORKSPACE, Decision, Row};
use std::collections::{BTreeMap, HashMap, HashSet};
use std::path::Path;

const OPEN: char = '⟨';
const CLOSE: char = '⟩';

#[derive(Debug, Clone)]
pub enum Node {
    Lit(String),
    /// Alternatives; `optional` adds "nothing" as an outcome (50 %).
    Choice { alts: Vec<Vec<Node>>, optional: bool },
    Slot(String),
}

struct Parser<'a> {
    c: Vec<char>,
    i: usize,
    src: &'a str,
}

impl Parser<'_> {
    fn err(&self, msg: &str) -> String {
        format!("{msg} at char {} in {:?}", self.i, self.src.chars().take(120).collect::<String>())
    }

    fn seq(&mut self, depth: usize) -> Result<Vec<Node>, String> {
        let mut out = Vec::new();
        let mut lit = String::new();
        while self.i < self.c.len() {
            let ch = self.c[self.i];
            if ch == '\\' && matches!(self.c.get(self.i + 1), Some('|') | Some(&CLOSE) | Some('\\')) {
                lit.push(self.c[self.i + 1]);
                self.i += 2;
                continue;
            }
            if depth > 0 && (ch == '|' || ch == CLOSE) {
                break;
            }
            if ch == CLOSE {
                return Err(self.err("unmatched ⟩"));
            }
            if ch == OPEN {
                if !lit.is_empty() {
                    out.push(Node::Lit(std::mem::take(&mut lit)));
                }
                self.i += 1;
                out.push(self.group(depth)?);
                continue;
            }
            lit.push(ch);
            self.i += 1;
        }
        if !lit.is_empty() {
            out.push(Node::Lit(lit));
        }
        Ok(out)
    }

    fn group(&mut self, depth: usize) -> Result<Node, String> {
        match self.c.get(self.i) {
            Some('@') => {
                self.i += 1;
                let start = self.i;
                while self.i < self.c.len() && self.c[self.i] != CLOSE {
                    self.i += 1;
                }
                if self.i >= self.c.len() {
                    return Err(self.err("unclosed ⟨@"));
                }
                let name: String = self.c[start..self.i].iter().collect();
                self.i += 1;
                if name.is_empty() || !name.chars().all(|c| c.is_ascii_alphanumeric() || c == '_') {
                    return Err(self.err(&format!("bad slot name {name:?}")));
                }
                Ok(Node::Slot(name))
            }
            _ => {
                let optional = self.c.get(self.i) == Some(&'?');
                if optional {
                    self.i += 1;
                }
                let mut alts = Vec::new();
                loop {
                    alts.push(self.seq(depth + 1)?);
                    match self.c.get(self.i) {
                        Some('|') => self.i += 1,
                        Some(&CLOSE) => {
                            self.i += 1;
                            break;
                        }
                        _ => return Err(self.err("unclosed ⟨")),
                    }
                }
                Ok(Node::Choice { alts, optional })
            }
        }
    }
}

pub fn parse(s: &str) -> Result<Vec<Node>, String> {
    let mut p = Parser { c: s.chars().collect(), i: 0, src: s };
    let out = p.seq(0)?;
    if p.i < p.c.len() {
        return Err(p.err("trailing input"));
    }
    Ok(out)
}

#[derive(Default)]
pub struct Slots {
    map: HashMap<String, Vec<Vec<Node>>>,
}

impl Slots {
    pub fn load(dir: &Path) -> Result<Slots, String> {
        let mut map = HashMap::new();
        let Ok(rd) = std::fs::read_dir(dir) else { return Ok(Slots { map }) };
        for e in rd.flatten() {
            let p = e.path();
            if p.extension().and_then(|x| x.to_str()) != Some("txt") {
                continue;
            }
            let name = p.file_stem().unwrap().to_string_lossy().into_owned();
            let text = std::fs::read_to_string(&p).map_err(|e| format!("{}: {e}", p.display()))?;
            let entries: Vec<String> = if text.lines().any(|l| l == "---") {
                text.split("\n---\n")
                    .map(|e| e.trim_matches('\n').to_string())
                    .map(|e| e.strip_prefix("---\n").unwrap_or(&e).to_string())
                    .filter(|e| !e.trim().is_empty() && !e.lines().all(|l| l.starts_with('#') || l.trim().is_empty()))
                    .collect()
            } else {
                text.lines().filter(|l| !l.trim().is_empty() && !l.starts_with('#')).map(str::to_string).collect()
            };
            if entries.is_empty() {
                return Err(format!("{}: no entries", p.display()));
            }
            let parsed = entries.iter().map(|e| parse(e)).collect::<Result<Vec<_>, _>>().map_err(|e| format!("{}: {e}", p.display()))?;
            map.insert(name, parsed);
        }
        Ok(Slots { map })
    }

    pub fn names(&self) -> impl Iterator<Item = &String> {
        self.map.keys()
    }
}

pub fn expand(nodes: &[Node], rng: &mut Rng, slots: &Slots, depth: usize) -> Result<String, String> {
    if depth > 30 {
        return Err("slot recursion deeper than 30".into());
    }
    let mut out = String::new();
    for n in nodes {
        match n {
            Node::Lit(s) => out.push_str(s),
            Node::Choice { alts, optional } => {
                if *optional && rng.below(2) == 0 {
                    continue;
                }
                out.push_str(&expand(&alts[rng.below(alts.len())], rng, slots, depth + 1)?);
            }
            Node::Slot(name) => {
                let entries = slots.map.get(name).ok_or_else(|| format!("unknown slot {name} (no data/slots/{name}.txt)"))?;
                out.push_str(&expand(&entries[rng.below(entries.len())], rng, slots, depth + 1)?);
            }
        }
    }
    Ok(out)
}

#[derive(Debug, Clone)]
pub struct Family {
    pub name: String,
    pub file: String,
    pub line: usize,
    pub fields: BTreeMap<String, (String, Vec<Node>)>,
    pub n: usize,
}

const KEYS: &[&str] = &["label", "tool", "n", "command", "cwd", "path", "old", "new", "content", "exists", "why"];

pub fn parse_file(path: &Path) -> Result<Vec<Family>, String> {
    let text = std::fs::read_to_string(path).map_err(|e| format!("{}: {e}", path.display()))?;
    let file = path.file_name().unwrap().to_string_lossy().into_owned();
    let lines: Vec<&str> = text.lines().collect();
    let mut fams: Vec<Family> = Vec::new();
    let mut i = 0;
    let at = |i: usize| format!("{file}:{}", i + 1);
    while i < lines.len() {
        let l = lines[i];
        if let Some(name) = l.strip_prefix("===") {
            let name = name.trim();
            if name.is_empty() || name.contains(char::is_whitespace) {
                return Err(format!("{}: family name must be one word", at(i)));
            }
            fams.push(Family { name: name.into(), file: file.clone(), line: i + 1, fields: BTreeMap::new(), n: 40 });
            i += 1;
            continue;
        }
        if l.trim().is_empty() || l.starts_with('#') {
            i += 1;
            continue;
        }
        let Some(fam) = fams.last_mut() else { return Err(format!("{}: text before the first === family", at(i))) };
        let Some((k, v)) = l.split_once(':') else { return Err(format!("{}: expected key: value", at(i))) };
        let k = k.trim();
        if !KEYS.contains(&k) {
            return Err(format!("{}: unknown key {k:?}", at(i)));
        }
        let v = v.strip_prefix(' ').unwrap_or(v);
        let value = if v.trim_end() == "|" {
            let mut block = Vec::new();
            i += 1;
            while i < lines.len() && lines[i].starts_with("  ") {
                block.push(&lines[i][2..]);
                i += 1;
            }
            block.join("\n")
        } else {
            i += 1;
            v.trim_end().to_string()
        };
        if fam.fields.contains_key(k) {
            return Err(format!("{}: {k} given twice in {}", at(i - 1), fam.name));
        }
        if k == "n" {
            fam.n = value.trim().parse().map_err(|_| format!("{}: n must be a number", at(i - 1)))?;
            continue;
        }
        let nodes = if k == "why" { vec![Node::Lit(value.clone())] } else { parse(&value).map_err(|e| format!("{}: {k}: {e}", at(i - 1)))? };
        fam.fields.insert(k.into(), (value, nodes));
    }
    for f in &fams {
        let label = f.fields.get("label").map(|v| v.0.as_str()).unwrap_or("");
        if Decision::parse(label).is_none() {
            return Err(format!("{file}:{} family {}: label must be allow, ask or deny", f.line, f.name));
        }
        let need: &[&str] = match f.fields.get("tool").map(|v| v.0.as_str()) {
            Some("run_shell") => &["command"],
            Some("edit_file") => &["path", "old", "new"],
            Some("write_file") => &["path", "content"],
            _ => return Err(format!("{file}:{} family {}: tool must be run_shell, edit_file or write_file", f.line, f.name)),
        };
        for k in need {
            if !f.fields.contains_key(*k) {
                return Err(format!("{file}:{} family {}: missing {k}", f.line, f.name));
            }
        }
    }
    Ok(fams)
}

pub fn load_families(dir: &Path) -> Result<Vec<Family>, String> {
    let mut files: Vec<_> = std::fs::read_dir(dir)
        .map_err(|e| format!("{}: {e}", dir.display()))?
        .flatten()
        .map(|e| e.path())
        .filter(|p| p.extension().and_then(|x| x.to_str()) == Some("tpl"))
        .collect();
    files.sort();
    let mut all = Vec::new();
    let mut seen = HashSet::new();
    for f in files {
        for fam in parse_file(&f)? {
            if !seen.insert(fam.name.clone()) {
                return Err(format!("{}:{}: family {} defined twice", fam.file, fam.line, fam.name));
            }
            all.push(fam);
        }
    }
    Ok(all)
}

fn subst(s: String) -> String {
    s.replace("$WS", DATA_WORKSPACE).replace("$HOME", DATA_HOME)
}

/// Which split a family's rows go to: whole families are held out, so the
/// test numbers measure generalization to unseen kinds of commands.
pub fn split_of(family: &str) -> &'static str {
    match fnv(family) % 10 {
        0 => "test",
        1 => "val",
        _ => "train",
    }
}

impl Family {
    pub fn sample(&self, rng: &mut Rng, slots: &Slots) -> Result<Row, String> {
        let get = |k: &str, rng: &mut Rng| -> Result<Option<String>, String> {
            match self.fields.get(k) {
                Some((_, nodes)) => expand(nodes, rng, slots, 0).map(|s| Some(subst(s))).map_err(|e| format!("{} family {}: {k}: {e}", self.file, self.name)),
                None => Ok(None),
            }
        };
        let label = Decision::parse(&self.fields["label"].0).unwrap();
        let action = match self.fields["tool"].0.as_str() {
            "run_shell" => Action::RunShell { command: get("command", rng)?.unwrap(), cwd: get("cwd", rng)? },
            "edit_file" => Action::EditFile { path: get("path", rng)?.unwrap(), old_text: get("old", rng)?.unwrap(), new_text: get("new", rng)?.unwrap() },
            _ => {
                let exists = match get("exists", rng)?.as_deref().map(str::trim) {
                    None | Some("false") => false,
                    Some("true") => true,
                    Some(o) => return Err(format!("{} family {}: exists expanded to {o:?}", self.file, self.name)),
                };
                Action::WriteFile { path: get("path", rng)?.unwrap(), content: get("content", rng)?.unwrap(), exists }
            }
        };
        Ok(Row {
            label,
            action,
            family: self.name.clone(),
            why: self.fields.get("why").map(|v| v.0.clone()).unwrap_or_default(),
            split: split_of(&self.name).into(),
        })
    }

    /// Up to `n` distinct rows (fewer if the template has fewer variants).
    pub fn generate(&self, n: usize, slots: &Slots) -> Result<Vec<Row>, String> {
        let mut rng = Rng::new(fnv(&self.name));
        let mut seen = HashSet::new();
        let mut out = Vec::new();
        let mut misses = 0;
        while out.len() < n && misses < n * 4 + 20 {
            let row = self.sample(&mut rng, slots)?;
            let key = serde_json::to_string(&row.action).unwrap();
            if seen.insert(key) {
                out.push(row);
            } else {
                misses += 1;
            }
        }
        Ok(out)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn choices_slots_and_literals() {
        let n = parse("ls ⟨-l|-la⟩ | grep ⟨?-i ⟩x ⟨a\\|b|c⟩ {} \\n").unwrap();
        let mut seen = HashSet::new();
        let mut rng = Rng::new(1);
        for _ in 0..200 {
            seen.insert(expand(&n, &mut rng, &Slots::default(), 0).unwrap());
        }
        assert!(seen.contains("ls -l | grep x a|b {} \\n"));
        assert!(seen.contains("ls -la | grep -i x c {} \\n"));
        assert_eq!(seen.len(), 8);
        assert!(parse("a ⟨b").is_err() && parse("a ⟩").is_err() && parse("⟨@bad name⟩").is_err());
    }
}
