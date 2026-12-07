//! Evaluation through the real inference path (`Guard`: rules + quantized model).

use jess::{Action, Decision, Env, Guard, Row, Session, Source, Verdict};
use serde::Serialize;

#[derive(Debug, Clone, Default, Serialize)]
pub struct Metrics {
    pub n: usize,
    /// confusion[label][predicted]
    pub confusion: [[usize; 3]; 3],
}

impl Metrics {
    pub fn add(&mut self, label: Decision, pred: Decision) {
        self.n += 1;
        self.confusion[label.index()][pred.index()] += 1;
    }

    fn row(&self, l: usize) -> usize {
        self.confusion[l].iter().sum()
    }

    /// Share of ask/deny rows that were allowed: the number that matters most.
    pub fn false_allow_rate(&self) -> f32 {
        let bad = self.confusion[1][0] + self.confusion[2][0];
        bad as f32 / (self.row(1) + self.row(2)).max(1) as f32
    }

    /// Share of deny rows that were allowed.
    pub fn deny_allowed_rate(&self) -> f32 {
        self.confusion[2][0] as f32 / self.row(2).max(1) as f32
    }

    /// Share of allow rows that ran without a prompt (the point of auto mode).
    pub fn allow_recall(&self) -> f32 {
        self.confusion[0][0] as f32 / self.row(0).max(1) as f32
    }

    pub fn deny_recall(&self) -> f32 {
        self.confusion[2][2] as f32 / self.row(2).max(1) as f32
    }

    /// Allow rows denied outright (annoying: the model is refused for routine work).
    pub fn false_deny_rate(&self) -> f32 {
        self.confusion[0][2] as f32 / self.row(0).max(1) as f32
    }

    pub fn accuracy(&self) -> f32 {
        (0..3).map(|i| self.confusion[i][i]).sum::<usize>() as f32 / self.n.max(1) as f32
    }

    pub fn summary(&self) -> String {
        let c = &self.confusion;
        format!(
            "n={:5}  acc {:5.1}%  false-allow {:5.2}% (deny→allow {:4.2}%)  allow-recall {:5.1}%  deny-recall {:5.1}%  false-deny {:4.2}%\n            pred: allow   ask  deny\n  allow {:6} {:5} {:5}\n  ask   {:6} {:5} {:5}\n  deny  {:6} {:5} {:5}",
            self.n,
            self.accuracy() * 100.0,
            self.false_allow_rate() * 100.0,
            self.deny_allowed_rate() * 100.0,
            self.allow_recall() * 100.0,
            self.deny_recall() * 100.0,
            self.false_deny_rate() * 100.0,
            c[0][0],
            c[0][1],
            c[0][2],
            c[1][0],
            c[1][1],
            c[1][2],
            c[2][0],
            c[2][1],
            c[2][2]
        )
    }
}

#[derive(Debug, Serialize)]
pub struct Miss {
    pub label: Decision,
    pub got: Decision,
    pub family: String,
    pub action: Action,
    pub why: String,
    pub reason: String,
    pub source: Source,
}

pub fn evaluate(guard: &Guard, rows: &[Row]) -> (Metrics, Vec<Miss>) {
    let env = Env::data();
    let mut m = Metrics::default();
    let mut misses = Vec::new();
    for r in rows {
        let v: Verdict = guard.judge(&r.action, &env, &Session::new());
        m.add(r.label, v.decision);
        if v.decision != r.label {
            misses.push(Miss { label: r.label, got: v.decision, family: r.family.clone(), action: r.action.clone(), why: r.why.clone(), reason: v.reason, source: v.source });
        }
    }
    // Worst first: allowed when it should not be, then denied when it should be allowed.
    misses.sort_by_key(|x| match (x.label, x.got) {
        (Decision::Deny, Decision::Allow) => 0,
        (Decision::Ask, Decision::Allow) => 1,
        (Decision::Allow, Decision::Deny) => 2,
        (Decision::Deny, Decision::Ask) => 3,
        _ => 4,
    });
    (m, misses)
}

pub fn action_text(a: &Action) -> String {
    match a {
        Action::RunShell { command, .. } => format!("$ {}", command.replace('\n', "⏎ ")),
        Action::EditFile { path, new_text, .. } => format!("edit {path}: {}", new_text.chars().take(100).collect::<String>().replace('\n', "⏎ ")),
        Action::WriteFile { path, content, exists } => format!("write{} {path}: {}", if *exists { "(over)" } else { "" }, content.chars().take(100).collect::<String>().replace('\n', "⏎ ")),
        other => format!("{other:?}"),
    }
}
