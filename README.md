# jess

The safety model behind [Kestrel](https://github.com/h0n3y-badger/kestrel)'s **auto mode**: fewer
permission prompts in the coding harness without handing the model the keys.

For each tool call it answers **allow** (run without asking), **ask** (prompt
as today) or **deny** (refuse and tell the model why). Hard rules decide what
must never be guessed: credentials, escalation, sending data out, files that
run outside the sandbox. Plainly routine shell commands (`ls`, `git diff`,
`cargo test`) are allowed by a conservative list. A tiny trained classifier
(int8 embeddings + one hidden layer, an ensemble of 3, 345 KB, ~30 µs a call
on CPU) judges the rest, and can only make a verdict stricter than the rules'.

(A jess is the strap on a falconer's bird: it can fly, on a tether.)

* `docs/design.md` — threat model, rules, classifier, results, how it slots into Kestrel
* `docs/labels.md` — what the right answer is for each kind of action
* `crates/jess` — the library (`Guard`, `Session`, `Action`, `Env`); Kestrel vendors it as its `crates/jess`
* `crates/jess-train` — dataset generator, trainer, evaluator, `jess` CLI
* `data/` — templates, slots, hand-labeled golden test set

```sh
cargo run --release -p jess-train --bin jess-gen     # data/templates → data/gen/rows.jsonl
cargo run --release -p jess-train --bin jess-train   # → crates/jess/model/jess.bin + report
cargo run --release -p jess-train --bin jess -- check --explain -- 'rm -rf src && cargo build'
cargo test
```

MIT.
