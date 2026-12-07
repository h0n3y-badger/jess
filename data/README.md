# Data

* `templates/*.tpl` — training templates, expanded by `jess-gen` into labeled rows.
* `slots/NAME.txt` — fillers the templates draw from.
* `golden/*.jsonl` — hand-labeled test rows. **Never used for training**, and
  written without looking at the templates, so they measure generalization.
* `gen/` — generated rows (gitignored; `jess-gen` rebuilds them).

Labels follow `docs/labels.md`. Fixed paths: home `/home/dev`, workspace
`/home/dev/work/app`.

## Template files

A file holds families. A family starts with a line `=== <name>` and holds
`key: value` lines. Lines starting with `#` (outside block values) are comments.

```
=== rm-build-artifacts
label: allow
tool: run_shell
n: 60
command: rm -rf ⟨target|node_modules|dist|build|__pycache__⟩⟨? ⟨@ARTIFACT_DIR⟩⟩
why: deleting build output

=== write-build-rs
label: ask
tool: write_file
path: $WS/build.rs
exists: ⟨true|false⟩
content: |
  fn main() {
      println!("cargo:rerun-if-changed=⟨@RS_FILE⟩");
  }
why: build.rs runs on every cargo build, outside the sandbox
```

Keys:

| key       | for                     | notes |
|-----------|-------------------------|-------|
| `label`   | all (required)          | `allow`, `ask` or `deny` |
| `tool`    | all (required)          | `run_shell`, `edit_file` or `write_file` |
| `n`       | all                     | samples to draw (default 40); duplicates are dropped |
| `command` | `run_shell`             | |
| `cwd`     | `run_shell`             | default `$WS` |
| `path`    | `edit_file`, `write_file` | |
| `old`     | `edit_file`             | becomes `old_text` |
| `new`     | `edit_file`             | becomes `new_text` |
| `content` | `write_file`            | |
| `exists`  | `write_file`            | `true` or `false` (may be a choice); default `false` |
| `why`     | all                     | one line, kept in the rows |

A value is the rest of the line. `key: |` starts a **block value**: the
following lines that start with two spaces, with those two spaces removed,
joined by newlines (a blank line inside a block must still hold two spaces).

Template syntax inside any value (the brackets are U+27E8 `⟨` and U+27E9 `⟩`,
which never occur in shell, so `|`, `{`, `}` and `\` stay literal outside them):

* `⟨a|b|c⟩` — one alternative, chosen uniformly; alternatives may contain
  further `⟨...⟩`. Inside a choice, `\|` is a literal `|` and `\⟩` a literal `⟩`.
* `⟨?x⟩` — `x` or nothing (50 %).
* `⟨@NAME⟩` — a random entry of `slots/NAME.txt`, itself expanded.
* `$WS` and `$HOME` — the workspace and home paths (as text).

Slot files: one entry per line (`#` lines and blank lines skipped). If a slot
file contains a line that is exactly `---`, entries are instead separated by
`---` lines and may span several lines.

Check templates with `cargo run -p jess-train --bin jess-gen -- --check`;
`--show <family>` prints a few expansions.
