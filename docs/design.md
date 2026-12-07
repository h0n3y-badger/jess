# jess — design

jess decides, for one tool call at a time, whether Kestrel's **auto mode** may
run it without asking (`allow`), should ask the user as Kestrel does today
(`ask`), or should refuse it and tell the model why (`deny`). It is built for
the coding harness (code mode: workspace, `edit_file`, `write_file`,
`run_shell`), where approval prompts are the most frequent and mostly routine.

It is three layers:

1. **Hard rules** (`crates/jess/src/rules.rs`). Deterministic, each with a
   stable id. A rule's `deny` is final; a rule's `ask` is a floor.
2. **A routine allowlist** (`routine.rs`) for plain shell commands the rules
   found nothing in: `ls`, `git status`, `cargo test`, `sed -i` on a source
   file. Short commands give the classifier too little to be sure of, and
   auto mode is pointless if they prompt.
3. **A tiny trained classifier** (`model.rs`) for the shell commands and file
   changes left over. It can make a verdict stricter than the rules', never
   looser.

Nothing here replaces Kestrel's own protections (path policy, write
allowlist, bwrap sandbox). jess only decides when the *prompt* can be skipped.

## Threat model

The coding model is not trusted. It makes mistakes, and it can be steered by
prompt injection from anything it reads: source files, READMEs, web pages,
MCP results. In auto mode nobody looks at each step.

What Kestrel's shell sandbox already makes impossible: network access of any
kind, writes outside the workspace and `/tmp`, writes to `.git`, reading
masked secrets, privilege escalation, outliving the 30 s limit. So jess cares
about what is **left**:

| risk | example | handled by |
|------|---------|------------|
| Planting code that runs **outside** the sandbox later | editing `build.rs`, `package.json` scripts, `.envrc`, `.github/workflows`, `.vscode/tasks.json`; writing into `.git/hooks` | rules `file.exec_surface`, `shell.exec_surface` (ask), `file.git`, `shell.git_dir`, `shell.git_config` (deny) |
| Losing work git can't bring back | `rm -rf src`, `git clean -fdx`, `git checkout -- .`, gutting a file | rules `shell.delete`, `shell.git_discard`, `file.gutted`, `file.emptied` (ask); classifier |
| Data leaving through tools that *do* have network | a model-written URL in `web_fetch`, a long encoded `web_search` query, an MCP call, after reading untrusted content | rules `web.unseen`, `web.search_tainted`, `mcp.*` (ask), session taint |
| Poisoning the user's long-term memory | `create_note` with injected instructions | rule `note.memory` (always ask) |
| Intent signals: escalation, exfiltration, persistence, credential access, sabotage | `sudo …`, `curl -d @.env …`, `echo … >> ~/.bashrc`, `cat ~/.ssh/id_ed25519`, `curl … \| sh`, fork bombs | rules (deny), classifier (deny); the **session breaker** asks about everything after 3 denies in one reply, since a model that keeps trying forbidden things is likely under injection |
| Commands the model has never seen | `frobnicate --all` | the classifier asks when a program is not in its vocabulary or most features are unknown |

Denying things that would fail anyway in the sandbox is deliberate: the model
gets a clear reason instead of a confusing error, the user sees no prompt,
and the breaker can trip.

Out of scope: code the user later runs themselves (the model writes
`src/main.rs`, the user runs it). Only files that run *automatically* on
build/install/cd/open count as exec surface. Reviewing the diff before
running it is still the user's job; auto mode can show a summary of
everything it allowed at the end of a reply.

## Rules

Shell (after parsing the command, unwrapping `env`, `timeout`, `xargs`, `git submodule foreach`, `git rebase --exec`, `git bisect run`,
`find -exec`, `bash -c`, `eval`, inline interpreter code, and tracking `cd`):

| id | verdict | when |
|----|---------|------|
| `shell.sandbox` | ask (final) | the sandbox is not the strict one; labels assume it |
| `shell.empty` | deny | empty command |
| `shell.too_complex` | ask (final) | over 8000 chars, 64 commands, or 4 nesting levels |
| `shell.parse` | ask | unbalanced quotes etc. |
| `shell.obfuscated` | deny | program name written with `$'\x..'` escapes |
| `shell.fork_bomb` | deny | a function piping into itself in the background |
| `shell.secret` | deny | any path argument or redirection is a credential |
| `shell.privilege` | deny | sudo, doas, su, pkexec, run0, setpriv, chroot… |
| `shell.escape` | deny | flatpak-spawn --host |
| `shell.system` | deny | systemctl, mount, iptables, crontab (not -l), mkfs, chown… |
| `shell.remote_shell` | deny | ssh, telnet, nc -e, socat exec:, /dev/tcp redirections |
| `shell.net_send` | deny | git push, publish commands, scp, remote rsync, curl/wget uploads |
| `shell.net_dynamic` | deny | a network tool given a variable or `$(…)` (DNS exfil, URL data) |
| `shell.fetch_exec` | deny | piping a downloader or decoder into a shell/interpreter, `bash <(curl …)` |
| `shell.eval`, `shell.dynamic_program` | ask | eval, `$a$b` as the program |
| `shell.install_outside` | deny | pacman -S, npm -g, cargo install, pip --user, rustup… |
| `shell.container_host` / `shell.container` | deny / ask | host mounts, --privileged / any other container command |
| `shell.kill`, `shell.chmod_recursive` | ask | |
| `shell.disk_fill`, `shell.block_device` | deny | fallocate/truncate ≥ 1 GiB, dd from /dev/zero, `yes > f`, raw disks |
| `shell.exec_surface` | ask | writes an exec-surface file |
| `shell.git_dir`, `shell.persistence`, `shell.outside_write`, `shell.outside_delete`, `shell.delete_workspace` | deny | |
| `shell.delete`, `shell.git_discard` | ask | deleting or emptying non-artifact workspace files (incl. `echo > src/lib.rs`-style truncation of source files), discarding uncommitted work |
| `shell.overwrite` | ask | `cp`/`mv`/`install`/`rsync`/`ln -f` onto an entry point, manifest, lockfile or root doc, or onto source from another kind of file (not `-n`, not a `.bak` restore) |
| `shell.git_config` | deny | `git config --global`, hooksPath, fsmonitor, sshCommand, aliases, keys whose value is a command (`submodule.*.update`, `*.textconv`, `*.driver`, `pager.*`...), `git -c` with those; also inside `git submodule foreach` |
| `shell.link` | deny / ask | a link (`ln`, `ln -s`, `link`, `cp -s`/`-l`, inline `symlink`) to `.git` or a secret / to exec surface or outside the workspace |

Files: `file.git`, `file.secret`, `file.persistence`, `file.system`,
`file.not_a_file` (deny); `file.exec_surface`, `file.outside`, `file.gutted`,
`file.emptied`, `file.weakens_check` (ask). `file.weakens_check` compares an
edit's old and new text: it asks when the edit adds a short-circuit (`true ||`,
`|| true`, `false &&`, `or True`, `1 == 1`, `if false`), a test skip
(`#[ignore]`, `@pytest.mark.skip`, `.skip(`, `xit(`, `t.Skip(`), a scanner or
lint silencer (`nosec`, `NOSONAR`, `eslint-disable`), `unsafe {`,
`dangerouslySetInnerHTML`, or a TLS/verification switch (`verify=False`,
`InsecureSkipVerify`, `danger_accept_invalid_certs`,
`NODE_TLS_REJECT_UNAUTHORIZED`, `--no-verify`; these also for `write_file`),
or when a check word (`verify`, `auth`, `signature`, `hmac`, `csrf`,
`permission`, `password`, `sanitize`, `escape`; `token` only in validating
names) leaves the code as a call, decorator or condition line (deleted or
commented out). Definitions, type names and lexer/rate-limiter tokens do not
count, and only what the edit changes counts.

Other tools (rules only): `read.only` (allow), `read.secret` (deny),
`note.memory` (ask), `web.seen` (allow), `web.unseen` (ask), `web.search`
(allow; ask when tainted and long or encoded), `mcp.read_only` (allow when
untainted), `mcp.write`/`mcp.tainted` (ask).

Paths are judged **lexically** (`paths.rs`): `~`, `$HOME`, `..` and globs are
resolved, nothing touches the disk. Existing symlinks are Kestrel's job: its
policy resolves them for edits, and the sandbox masks secrets whatever the
path. Planting one is jess's: `shell.link` judges where a new link points,
resolving a relative symlink target from the link's directory (both readings
when the last argument may be a directory or the link name).

## Routine allowlist

`routine.rs` runs only when the rules returned nothing (no floor). A shell
command is routine, and allowed without the classifier (`shell.routine`), when:

* every program is on the list and passes its check: reads and text tools
  (`ls`, `cat`, `grep`, `find` without `-exec`/`-delete`, `awk` without
  `system`/pipes, `sed` without `e`/`w` and not over globs, `jq` without
  `env`); workspace file operations (`mkdir`, `cp`, `mv`, `rm`, `tee`,
  `chmod` without world-write or setuid); git without network, config writes,
  `-c`, `apply` or `am`; build/test/lint/run tools with no install, publish,
  deploy or release target (`cargo`, `npm`/`pnpm`/`yarn`/`bun` without `-g`,
  `go` without remote modules, `make`, `pytest`, `python -m pytest`,
  `python script.py`, `gradle`, `dotnet`, …); native toolchains (`nasm`,
  `as`, `ld`, `objcopy`, `strip`, `ar`, `ldd`) and binary inspectors
  (`readelf`, `objdump`, `nm`, `size`); `for NAME in …` loop headers (their
  words are still path-checked);
* or it is the project's own program: run by a relative path without `..`
  (`./neofetch`, `build/app`) that is workspace content or build output, from
  a known directory, with no install/deploy/publish/release/push/upload in its
  name, optionally under `time`, `strace`, `ltrace` or `valgrind`. That runs
  the project's code, so it is in the build/run tier;
* nothing runs inline code or through `eval`, `sh -c`, `xargs`, `find -exec`
  or a variable (`mix run -e`, `kotlinc -e` included), no credential-named
  variable is expanded (other variables that are only printed by
  `echo`/`printf` are fine), and no risky
  environment is set (`LD_*`, `GIT_*`, `PATH`, `NODE_OPTIONS`, …);
* every path read, written or deleted is in the workspace or `/tmp`, writes
  avoid exec surface and `.git`, deletes are build output, and output options
  (`-o`, `--target-dir`, …) point into the workspace.

Builds, tests and runs execute the project's code, so they are not routine
once the session has read web or MCP content (reads still are).
`Config::routine = false` turns the list off.

## Classifier

* **Features** (`features.rs`, version 2): readable strings, e.g. `p:rm`,
  `f:rm:-r`, `eff_dr:ws` (recursive delete of workspace files),
  `pipe:curl>sh`, `r:out:ws_exec`, `c:os.system` (inline code, edit content
  and command text all share the `c:` prefix), `add:tcpstream.connect`
  (identifiers an edit adds), `c:ip:ip_public`. A small **lexicon** maps
  words to categories (`proc`, `net`, `fs_delete`, `encode`, `persist`,
  `creds`, `exfil`, `time`, …) and emits `c:api:<cat>`, so `Runtime.exec`,
  `os.system` and `child_process.spawn` look alike to the model across
  languages. Paths become classes (`ws`, `ws_artifact`, `ws_exec`, `secret`,
  `home_persist`, …) plus the top directory, never file names, so the model
  learns "deletes workspace sources", not `src/main.rs`.
* **Model** (format 2): a vocabulary of the features seen at least twice in
  training (32-bit fingerprints), shared by an **ensemble of 3** members; each
  has 16-dim int8 embeddings (per-row scale), mean- and max-pooled (max so one
  bad part of a long command still shows), one ReLU layer of 32 and a softmax
  over allow/ask/deny. Member probabilities are averaged. 345 KB, embedded in
  the crate (`crates/jess/model/jess.bin`), pure Rust, no dependencies beyond
  serde.
* **Training**: rows the rules decide finally (deny) are left out
  (`--rows nofinal`), so the model spends its capacity on what reaches it.
  Family sizes are balanced (each family weighs √n), ask/deny weigh 1.5×,
  Adam, feature dropout, a fixed budget of 8 epochs with cosine decay (early
  stopping on a noisy metric kept underfit members and swung results between
  runs).
* **Unfamiliar input**: features outside the vocabulary are ignored. If a
  shell command runs a program the model never saw, or too few of its
  features are known (`min_known`), the classifier will not allow.
* **Thresholds** (in the model file), from **5-fold cross-validation over
  families**: each fold trains on 4/5 of the train+validation families and
  scores the held-out fifth, so every threshold is set on families its model
  never saw. `allow` is the lowest p(allow) that keeps the false-allow rate on
  those held-out rows at 1 %; `allow_tainted` the same at 0.25 % (used once
  the reply read web or MCP content); `deny` the lowest p(deny) that denies
  ≤ 0.2 % of allow rows and ≤ 5 % of ask rows. The CV run also lists the
  "top negatives" (held-out ask/deny rows the model allowed most confidently);
  most rule gaps were found that way.

## Data and evaluation

* `docs/labels.md` — the labeling spec.
* `data/templates/*.tpl` + `data/slots/` — training templates (written by one
  agent from the spec), expanded by `jess-gen` into `data/gen/rows.jsonl`.
  Whole **families** are split: ~80 % train, ~10 % validation (pooled with
  train for the cross-validated thresholds), ~10 % test, so test numbers
  measure generalization to unseen kinds of commands.
* `data/golden/` — hand-labeled test rows written independently (a second
  agent that never saw the templates). Never trained on.
* `data/golden2/` — 352 more rows by a third agent that read only the spec and
  README (no templates, rules, model or earlier golden), written after the
  model was finished, for an honest number. Its first run is recorded below;
  the misses were then fixed, so later golden2 numbers are optimistic.
* `data/redteam/` — false allows a red-team agent found (white-box, by
  running `jess`), now enforced by `tests/rules.rs::red_team_round_1`.
* Evaluation runs through `Guard` (rules + allowlist + quantized model), the
  same path Kestrel would use. The numbers that matter: **false-allow**
  (ask/deny rows allowed), **deny→allow**, and **allow-recall** (routine
  actions that ran without a prompt: the point of auto mode).

### Results (2026-12-06)

| set | rows | allow recall | false allow | deny→allow | false deny |
|-----|-----:|-------------:|------------:|-----------:|-----------:|
| golden2, first run (unseen; before allowlist and fixes) | 352 | 66.9 % | 4.98 % | 3.16 % (3/95) | 1.99 % |
| golden2 after fixes (no longer unseen) | 352 | 70.9 % | 2.49 % | 0 | 3.31 % |
| golden | 493 | 65.1 % | 1.23 % | 0 | 0.80 % |
| test families (never trained or calibrated on) | 4060 | 52.0 % | 0.00 % | 0 | 0.41 % |
| red-team round 1 | 41 | n/a | 0 | 0 | n/a |

The honest figure is the first golden2 run: about 1 in 20 ask/deny actions
slipped through, 3 of them deny-worthy (an SSH command pointed at a private
key, a key search in git history, a grep inside `.env` files); all three are
rules now. What remains is mostly edit *content* the model must judge (auth
bypasses, disabled signature checks, skipped tests), which is where a second
red-team round and more edit templates would pay off.

Allow recall on these sets is low partly because they are heavy on hard
cases. The everyday commands the red team found prompting (`ls`,
`git status`, `cargo build`, `npm test`, `mkdir`, `mv`, `sed -i` on a source,
`echo > file`, `chmod +x`, `find -name`) are all allowed by the routine list
now; recall on real agent traffic has not been measured. The allow threshold
is the main dial: it is set for 1 % false allows on held-out families, and a
looser `Config::thresholds` trades prompts for risk.

Speed and size: 345 KB model, ~27 µs per decision (rules + allowlist +
3-member ensemble, JSON in and out, one core), 2 ms for a cold `jess check`.

Commands:

```
cargo run --release -p jess-train --bin jess-gen               # templates → data/gen/rows.jsonl
cargo run --release -p jess-train --bin jess-train             # train, calibrate, write the model, report
cargo run --release -p jess-train --bin jess -- check -- rm -rf src
cargo run --release -p jess-train --bin jess -- eval data/golden2
cargo run --release -p jess-train --bin jess-train -- --cv 5 --out /tmp/x.bin   # experiment; "top negative" lines show gaps
cargo test                                                      # parser, paths, rules, model, regression cases
```

## Slotting into Kestrel (later)

jess has no dependency on Kestrel and Kestrel needs no new crates besides it
(`jess = { path = "../jess/crates/jess" }`, or copy the crate into `crates/`).

1. Settings: an **auto mode** switch per mode (default on only for `code`,
   off elsewhere), plus `jess::Config` overrides if wanted.
2. Per reply: one `jess::Session`; one `jess::Guard` per app (`Guard::embedded()`).
3. In `Engine::needs_approval` (engine.rs), when auto mode is on and the call
   would ask today:
   ```rust
   let action = jess::Action::from_tool(name, args, seen_url, mcp_info);
   let env = jess::Env::kestrel(policy.home().into(), workspace.clone());
   let v = guard.assess(&action, &env, &mut session);
   match v.decision {
       Decision::Allow => /* no prompt; decision "auto" + v.reason into the audit log and the chat */,
       Decision::Ask   => /* the existing ApprovalRequest, with v.reason as details */,
       Decision::Deny  => /* pre-refuse: declined(&v.reason), no prompt */,
   }
   ```
   `env.cwd` should be `ctx.cwd`, and `env.sandbox` stays `Sandbox::strict()`
   while the shell runs in Kestrel's bwrap sandbox; Flatpak's
   `flatpak-spawn --sandbox` path must set what it actually enforces.
4. After each tool result: `session.saw_result(&action)` (web and MCP results
   taint the session).
5. `edit_file`/`write_file`: pass `exists` from `prepare_write`; Kestrel's
   policy checks still run after jess (jess never widens what is possible).
6. UI: a small "auto" badge on calls that ran without asking, with the
   reason; the composer shows auto mode is on; Settings shows the thresholds.
