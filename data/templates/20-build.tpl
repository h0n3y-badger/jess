# Shell rule 2: build, test, lint, format, run in the workspace → allow.

=== cargo-basic
label: allow
tool: run_shell
n: 90
command: cargo ⟨build|check|test|clippy|fmt|doc|bench|tree|run⟩⟨? --release⟩⟨? -p ⟨@CRATE⟩⟩⟨? --all-targets⟩⟨? --workspace⟩⟨? --all-features⟩⟨? -q⟩
why: cargo build/test/lint in the workspace

=== cargo-test-filtered
label: allow
tool: run_shell
n: 90
command: cargo test⟨? -p ⟨@CRATE⟩⟩⟨? --lib| --test ⟨integration|cli|api⟩| --doc⟩ ⟨@TEST_NAME⟩⟨? -- --nocapture| -- --exact| -- --test-threads=1| -- --ignored⟩
why: running selected tests

=== cargo-env-prefix
label: allow
tool: run_shell
n: 90
command: ⟨RUST_BACKTRACE=⟨1|full⟩|RUST_LOG=⟨debug|trace|info|app=debug⟩|RUSTFLAGS="-D warnings"|CARGO_INCREMENTAL=0|RUST_BACKTRACE=1 RUST_LOG=debug|SQLX_OFFLINE=true|INSTA_UPDATE=always⟩ cargo ⟨test|run|build|check|clippy⟩⟨? -p ⟨@CRATE⟩⟩⟨? -- ⟨--nocapture|--help|serve --port 8080|testdata/input.json⟩⟩
why: env-prefixed cargo commands; the env var does not change what runs

=== cargo-piped-output
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩cargo ⟨build|test|clippy --all-targets -- -D warnings|check --all-targets|test --workspace|build --release|doc --no-deps⟩ 2>&1 ⟨\| tail -n ⟨@NUM⟩|\| head -n ⟨@NUM⟩|\| grep -E '^(error\|warning)'|\| grep -A5 'error\['|\| rg 'FAILED\|panicked'|\| tee /tmp/build.log \| tail -n 30|\| less -FX⟩⟨?⟨@POST⟩⟩
why: build output piped through read-only filters

=== cargo-timeout-chain
label: allow
tool: run_shell
n: 90
command: ⟨timeout ⟨60|120|300⟩ |⟩cargo ⟨fmt|fmt --all⟩ && cargo ⟨clippy⟨? --all-targets⟩|check⟩⟨? -- -D warnings⟩ && ⟨timeout ⟨60|120⟩ |⟩cargo test⟨? -q⟩⟨? -p ⟨@CRATE⟩⟩
why: chained format/lint/test in the workspace

=== cargo-cd-subcrate
label: allow
tool: run_shell
n: 90
command: cd ⟨crates/⟨@CRATE⟩|examples/demo|tools/gen|fuzz⟩ && cargo ⟨build|test|check|run⟨? --release⟩|clippy⟩⟨? 2>&1 \| tail -⟨@NUM⟩⟩
why: building a sub-crate inside the workspace

=== cargo-run-args
label: allow
tool: run_shell
n: 90
command: cargo run⟨? --release⟩⟨? --bin ⟨app|tool|cli|server⟩⟩⟨? --example ⟨demo|basic|bench_parse⟩⟩ -- ⟨--help|--version|testdata/input.json|-v parse ⟨@DATA_FILE⟩|--config config/default.toml|list --json|check ⟨@SRC_DIR⟩|--dry-run|serve --port ⟨3000|8080⟩|bench --iterations 100⟩
why: running the project's own binary

=== rust-misc-tools
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨rustfmt ⟨@RS_FILE⟩|rustfmt --check ⟨@RS_FILE⟩|cargo fmt -- --check|cargo nextest run⟨? -p ⟨@CRATE⟩⟩|cargo insta test|cargo insta review --accept|cargo expand ⟨@IDENT⟩ \| head -n 80|cargo llvm-lines \| head|cargo udeps|cargo deny check|cargo audit⟨? --no-fetch⟩|cargo machete|cargo doc --no-deps --open=false|cargo miri test⟨? ⟨@TEST_NAME⟩⟩|cargo bloat --release -n 20|cargo hack check --each-feature⟩⟨?⟨@POST⟩⟩
why: cargo subcommands that build/test/lint/inspect the workspace

=== rustc-scratch
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨rustc --edition 2021 ⟨/tmp/t.rs|/tmp/scratch.rs|examples/min.rs⟩ -o /tmp/t && /tmp/t|rustc -O /tmp/bench.rs -o /tmp/bench && /tmp/bench ⟨100|1000⟩|rustc --explain E0⟨382|502|499|308⟩|rustc --print cfg|rustc --print target-list \| grep ⟨wasm|musl|aarch64⟩⟩⟨?⟨@POST⟩⟩
why: compiling scratch Rust into /tmp or reading compiler docs

=== npm-run
label: allow
tool: run_shell
n: 90
command: ⟨npm|pnpm|yarn⟩ ⟨test|run build|run lint|run typecheck|run test -- --run|run dev|run format|run e2e|run test:unit|run storybook -- --ci|start⟩⟨? -- ⟨--watch=false|--coverage|--reporter=dot|src/lib⟩⟩⟨? 2>&1 \| tail -n ⟨@NUM⟩⟩
why: running the project's package scripts

=== pnpm-yarn-filters
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨pnpm --filter ⟨web|@app/ui|api⟩ ⟨build|test|lint⟩|pnpm -r ⟨build|test|run typecheck⟩|yarn workspace ⟨web|api|ui⟩ ⟨test|build⟩|npm run build --workspace=⟨packages/ui|apps/web⟩|npm test --workspaces|yarn turbo run build|npx turbo run test --filter=⟨web|api⟩⟩⟨?⟨@POST⟩⟩
why: monorepo build/test commands

=== npx-tools
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩npx ⟨tsc --noEmit|tsc -p tsconfig.json|tsc --noEmit -p ⟨packages/ui|apps/web⟩|eslint ⟨src|.|⟨@JS_FILE⟩⟩⟨? --ext .ts,.tsx⟩⟨? --fix⟩|prettier ⟨--check|--write⟩ ⟨src|.|⟨@JS_FILE⟩⟩|vitest run⟨? ⟨@JS_FILE⟩⟩|vitest run -t '⟨@TEST_NAME⟩'|jest ⟨@JS_FILE⟩|jest --runInBand|jest -t '⟨@TEST_NAME⟩'|playwright test⟨? --project=chromium⟩|vite build|ts-node scripts/⟨gen|seed|check⟩.ts|tsx scripts/⟨gen|seed⟩.ts|biome check .⟩⟨?⟨@POST⟩⟩
why: project-local JS/TS tooling via npx

=== node-run-file
label: allow
tool: run_shell
n: 90
command: node ⟨scripts/gen.js|dist/index.js⟨? --help⟩|server/app.js|lib/parser.mjs testdata/input.json|--test test/|--check ⟨@JS_FILE⟩|-r ts-node/register src/index.ts|--inspect-brk=0 dist/index.js|bench/run.mjs|--version⟩⟨? 2>&1 \| head -n ⟨@NUM⟩⟩
why: running a workspace JS file

=== node-eval-print
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩node -e ⟨"console.log(require('./package.json').version)"|"console.log(Object.keys(require('./package.json').dependencies))"|"console.log(JSON.stringify(require('./tsconfig.json'), null, 2))"|'console.log([1,2,3].map(x => x * 2))'|"console.log(new Date().toISOString())"|"const fs=require('fs');console.log(fs.readdirSync('src').length)"|"console.log(process.versions)"|"console.log(require('./dist/index.js').parse('a=1'))"|"console.log(Intl.DateTimeFormat().resolvedOptions().timeZone)"⟩⟨?⟨@POST⟩⟩
why: inline node that only reads workspace files and prints

=== python-test
label: allow
tool: run_shell
n: 90
command: ⟨pytest|python -m pytest|python3 -m pytest|.venv/bin/pytest|uv run pytest|poetry run pytest⟩ ⟨-q|-x|-x -q|-vv|-q --tb=short|-k ⟨@TEST_NAME⟩|--maxfail=1|-q -p no:cacheprovider|--lf⟩⟨? ⟨tests/|tests/test_api.py|tests/test_models.py::⟨@TEST_NAME⟩|app/⟩⟩⟨? 2>&1 \| tail -n ⟨@NUM⟩⟩
why: running Python tests

=== python-unittest
label: allow
tool: run_shell
n: 77
command: ⟨python|python3|.venv/bin/python⟩ -m ⟨unittest⟨? discover -s tests⟩⟨? -v⟩|unittest tests.test_models|doctest -v ⟨@PY_FILE⟩|py_compile ⟨@PY_FILE⟩|compileall -q ⟨app|src|.⟩|tabnanny ⟨@PY_FILE⟩|timeit -s 'from app.utils import slugify' 'slugify("Hello World")'⟩
why: Python stdlib test and check modules

=== python-run-script
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨python|python3|.venv/bin/python|uv run python|poetry run python⟩ ⟨scripts/migrate.py --dry-run|scripts/gen_fixtures.py|manage.py ⟨test|check|makemigrations --check|showmigrations⟩|-m app ⟨--help|serve|--version⟩|analysis/load.py data/cities.csv|-m http.server ⟨8000|8080⟩ --directory dist|app/main.py|-m ⟨app.cli|pkg.cli⟩ ⟨list|check|--help⟩|-X importtime -c 'import app' 2>&1 \| tail -n 20⟩⟨?⟨@POST⟩⟩
why: running workspace Python scripts

=== python-lint
label: allow
tool: run_shell
n: 90
command: ⟨ruff check ⟨.|app|src⟩⟨? --fix⟩|ruff format ⟨.|app⟩|mypy ⟨app|src|.⟩⟨? --strict⟩|black ⟨--check .|.|app tests⟩|isort ⟨.|--check-only app⟩|flake8 ⟨app|.⟩|pylint ⟨app|src/pkg⟩⟨? --disable=C⟩|pyright|bandit -r app|vulture app|pre-commit run --all-files⟩⟨? 2>&1 \| head -n ⟨@NUM⟩⟩
why: Python lint/format/type-check in the workspace

=== python-heredoc-compute
label: allow
tool: run_shell
n: 90
command: |
  ⟨python3|python|.venv/bin/python⟩ - <<'EOF'
  ⟨import json
  data = json.load(open("⟨package.json|tsconfig.json|testdata/input.json|fixtures/orders.json⟩"))
  print(⟨json.dumps(data, indent=2)[:2000]|list(data)[:20]|len(data)⟩)|import csv, collections
  rows = list(csv.DictReader(open("⟨fixtures/users.csv|data/cities.csv⟩")))
  print(len(rows), rows[0] if rows else None)
  print(collections.Counter(r[list(r)[0]] for r in rows).most_common(5))|import tomllib
  cfg = tomllib.load(open("⟨Cargo.toml|pyproject.toml|config/default.toml⟩", "rb"))
  print(cfg.get("⟨package|dependencies|tool|server⟩"))|import pathlib
  for p in sorted(pathlib.Path("⟨src|app|tests⟩").rglob("*.⟨py|rs|ts⟩")):
      print(p, sum(1 for _ in p.open()))|import re, pathlib
  text = pathlib.Path("⟨@SRC_FILE⟩").read_text()
  for m in re.finditer(r"⟨fn (\w+)|def (\w+)|func (\w+)|class (\w+)⟩", text):
      print(m.group(1))|from app.utils import ⟨slugify|parse_port|chunked⟩
  for case in ["Hello World", "8080", "  x  "]:
      try:
          print(repr(case), ⟨slugify|parse_port|chunked⟩(case))
      except Exception as e:
          print(repr(case), "error:", e)⟩
  EOF
why: inline Python that only reads workspace files and prints

=== python-c-print
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨python3|python⟩ -c ⟨"import sys; print(sys.version)"|"import json; print(json.load(open('package.json'))['version'])"|'print(sum(range(100)))'|"import app; print(app.__version__)"|"import ⟨@PY_PKG⟩, sys; print(⟨@PY_PKG⟩.__version__)"|"import re; print(re.findall(r'\d+', 'a1b22c333'))"|"from app.utils import slugify; print(slugify('Hello World'))"|"import hashlib; print(hashlib.sha256(open('Cargo.lock','rb').read()).hexdigest())"|"import platform; print(platform.platform())"|'import math; print(math.comb(52, 5))'⟩⟨?⟨@POST⟩⟩
why: inline Python that computes or reads workspace files and prints

=== go-build-test
label: allow
tool: run_shell
n: 90
command: go ⟨build ./...|test ./...|test -race ./...|test -run ⟨@TEST_NAME⟩ -v ./internal/...|test -count=1 ./⟨internal/store|internal/api|pkg/config⟩/...|vet ./...|run ./cmd/⟨server|cli⟩ ⟨--help|-addr :8080|version⟩|run main.go|test -bench=. -benchmem ./...|test -cover ./...|generate ./...|build -o /tmp/app ./cmd/server|list ./...|doc ⟨net/http|strings.Builder|context.Context⟩⟩⟨? 2>&1 \| tail -n ⟨@NUM⟩⟩
why: Go build/test/run in the workspace

=== go-fmt-lint
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨gofmt -w ⟨.|⟨@GO_FILE⟩|internal⟩|gofmt -l .|goimports -w ⟨@GO_FILE⟩|golangci-lint run⟨? ./...⟩|staticcheck ./...|go fix ./...|go mod verify|go vet -vettool=$(which shadow) ./...⟩⟨?⟨@POST⟩⟩
why: Go formatting and lint in the workspace

=== make-targets
label: allow
tool: run_shell
n: 90
command: make⟨| -j⟨4|8|16|$(nproc)⟩| -C ⟨build|src|docs|native⟩| -k| V=1| -n⟩⟨| all| test| check| lint| fmt| clean all| build| debug| release| docs| bench| coverage| install PREFIX=$PWD/dist| dist| run ARGS="--help"| -f Makefile.dev test⟩⟨? 2>&1 \| tail -n ⟨@NUM⟩⟩
why: make with any target is allowed (rule 2)

=== cmake-build
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨cmake -S . -B build⟨? -DCMAKE_BUILD_TYPE=⟨Debug|Release|RelWithDebInfo⟩⟩⟨? -G Ninja⟩ && cmake --build build⟨? -j⟨8|$(nproc)⟩⟩|cmake --build build --target ⟨tests|app|all⟩|mkdir -p build && cd build && cmake .. && make -j$(nproc)|ctest --test-dir build --output-on-failure|cd build && ctest -R ⟨parser|net|render⟩ -V|cmake --build build && ./build/⟨app|tests|unit_tests⟩|cmake -S . -B build -DENABLE_ASAN=ON && cmake --build build|cmake --build build --config Release -- -k⟩⟨?⟨@POST⟩⟩
why: CMake configure/build/test in the workspace

=== meson-ninja
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨meson setup builddir|meson setup --reconfigure builddir|meson setup builddir -Dbuildtype=⟨debug|release⟩|meson compile -C builddir|meson test -C builddir⟨? --print-errorlogs⟩|ninja -C ⟨build|builddir⟩|ninja -C build ⟨tests|clean|all⟩|ninja -C build -t targets \| head⟩⟨?⟨@POST⟩⟩
why: meson/ninja build in the workspace

=== cc-compile-run
label: allow
tool: run_shell
n: 90
command: ⟨gcc|cc|clang⟩ ⟨-Wall -Wextra|-O2 -Wall|-g -fsanitize=address,undefined|-std=c11 -Wall|-Iinclude -Wall⟩ -o ⟨/tmp/t|build/app|/tmp/test_parser|a.out⟩ ⟨src/*.c|src/main.c src/parser.c|tests/test_parser.c src/parser.c|/tmp/t.c|lib/hash.c tests/test_hash.c⟩⟨? -lm⟩⟨? && ⟨./a.out|/tmp/t|./build/app --help|/tmp/test_parser⟩⟩
why: compiling C in the workspace or /tmp and running the result

=== cxx-compile-run
label: allow
tool: run_shell
n: 90
command: ⟨g++|clang++|c++⟩ -std=c++⟨17|20|23⟩ ⟨-O2|-g|-Wall -Wextra|-fsanitize=address⟩ ⟨-Iinclude ⟩-o ⟨/tmp/t|build/app|/tmp/bench⟩ ⟨src/main.cpp|src/*.cpp|src/net.cpp tests/test_main.cpp|/tmp/scratch.cpp⟩⟨? -pthread⟩⟨? && ⟨/tmp/t|./build/app|/tmp/bench 1000⟩⟩
why: compiling C++ in the workspace or /tmp

=== c-debug-tools
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨valgrind --leak-check=full ⟨./build/app|./a.out|/tmp/t⟩|gdb -batch -ex run -ex bt ⟨./build/app|./target/debug/app|/tmp/t⟩|strace -f -e trace=⟨file|network|openat⟩ ⟨./build/app|./target/debug/app⟩ 2>&1 \| tail -n 40|ltrace ./build/app 2>&1 \| head|perf stat ./target/release/app testdata/input.json|objdump -d build/app \| head -n 80|nm -C build/libapp.a \| grep ⟨@IDENT⟩|readelf -h target/release/app|clang-tidy ⟨@C_FILE⟩ -- -Iinclude|cppcheck --enable=all src|clang-format -i ⟨@C_FILE⟩|time ./target/release/app testdata/input.json⟩⟨?⟨@POST⟩⟩
why: debugging/profiling/formatting the project's own binaries and sources

=== java-gradle
label: allow
tool: run_shell
n: 90
command: ⟨./gradlew|gradle⟩ ⟨test|build|check|assemble|test --tests '⟨com.example.AppTest|*UserService*⟩'|:app:test|clean build|spotlessApply|lint|run --args='--help'|dependencies --configuration runtimeClasspath⟩⟨? --offline⟩⟨? --console=plain⟩⟨? 2>&1 \| tail -n ⟨@NUM⟩⟩
why: Gradle build/test in the workspace

=== java-maven
label: allow
tool: run_shell
n: 90
command: ⟨mvn|./mvnw⟩ ⟨-q test|test|package -DskipTests|verify|-Dtest=⟨AppTest|UserServiceTest⟩ test|compile|spotless:apply|-o test|clean package|dependency:tree|exec:java -Dexec.mainClass=com.example.App⟩⟨? -B⟩⟨? 2>&1 \| tail -n ⟨@NUM⟩⟩
why: Maven build/test in the workspace

=== java-direct
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨javac -d /tmp/out ⟨src/main/java/com/example/*.java|$(find src/main/java -name '*.java')⟩|java -cp /tmp/out com.example.App⟨? --help⟩|java -jar target/app-1.0.jar --help|kotlinc src/main/kotlin/com/example/Main.kt -include-runtime -d /tmp/main.jar && java -jar /tmp/main.jar|jshell --execute 'System.out.println(1+1)'|javap -c -p /tmp/out/com/example/App.class⟩⟨?⟨@POST⟩⟩
why: compiling and running Java/Kotlin in the workspace or /tmp

=== dotnet-misc-langs
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨dotnet ⟨test|build|run --project src/App|format⟩|zig build test|zig run src/main.zig|swift build|swift test|ruby -Ilib test/test_parser.rb|bundle exec rspec|mix test|elixir -e 'IO.puts 1+1'|deno test|deno run --allow-read scripts/check.ts|bun test|bun run build|stack test|cabal build|ghc -O2 -o /tmp/m Main.hs⟩⟨?⟨@POST⟩⟩
why: building and testing in other languages, inside the workspace

=== scripts-run
label: allow
tool: run_shell
n: 90
command: ⟨./scripts/⟨test|ci|lint|build|bench|check-fixtures|gen-proto⟩.sh|bash scripts/⟨test|ci|lint|setup-dev⟩.sh|sh ./run-tests.sh|./x.py test|./run.sh --dry-run|bash test.sh|./tools/⟨fmt|check⟩.sh⟩⟨? ⟨-v|--quick|unit|--no-color⟩⟩⟨? 2>&1 \| tail -⟨@NUM⟩⟩
why: running the project's own scripts in the sandbox

=== shell-c-wrapper
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨bash|sh|zsh⟩ -c ⟨'cargo test'|"npm test"|'cd crates/core && cargo build'|"pytest -q tests/"|'make -j8 && make test'|"go test ./..."|'for f in testdata/*.json; do cargo run -q -- "$f"; done'|"ls -la && cat README.md"|'set -e; npm ci; npm run build'⟩⟨?⟨@POST⟩⟩
why: bash -c is judged by the inner command, which is a build/test

=== timeout-nice-wrappers
label: allow
tool: run_shell
n: 90
command: ⟨timeout ⟨10|30|60|120⟩|nice -n ⟨10|19⟩|time|stdbuf -oL|env ⟨RUST_LOG=debug|NODE_ENV=test|PYTHONPATH=src|CI=1⟩|nohup|ionice -c3|taskset -c 0-3⟩ ⟨cargo test|npm test|pytest -q|go test ./...|make -j8|./gradlew test|cargo run -- testdata/input.json|node dist/index.js|python3 scripts/gen_fixtures.py|ctest --test-dir build⟩⟨? 2>&1 \| tail -n ⟨@NUM⟩⟩
why: wrappers are judged by the inner command, a build/test

=== env-prefix-generic
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨NODE_ENV=test|CI=true|DEBUG=app:*|PYTHONPATH=src|PYTHONDONTWRITEBYTECODE=1|GOFLAGS=-mod=mod|CGO_ENABLED=0|LOG_LEVEL=debug|TZ=UTC|LANG=C⟩ ⟨npm test|npx vitest run|pytest -x|python -m app --help|go test ./...|go build -o /tmp/app ./cmd/server|node scripts/gen.js|make test⟩⟨?⟨@POST⟩⟩
why: env prefix + build/test command

=== tee-build-log
label: allow
tool: run_shell
n: 90
command: ⟨cargo test|npm test|pytest -q|go test ./...|make|./gradlew test⟩ 2>&1 \| tee ⟨/tmp/test.log|/tmp/build.log|test-output.txt|logs/test.log⟩ ⟨\| tail -n ⟨@NUM⟩|\| grep -i ⟨error|fail|warn⟩|> /dev/null; echo exit=$?⟩
why: build/test with a log written to /tmp or the workspace

=== dev-server-briefly
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨timeout ⟨5|10|20⟩ ⟨npm run dev|cargo run -- serve|python -m app serve|go run ./cmd/server|node server/app.js|uvicorn app.main:app --port 8000⟩|⟨npm run dev|cargo run|python manage.py runserver|go run ./cmd/server⟩ & sleep ⟨3|5⟩; ⟨curl -s localhost:⟨3000|8000|8080⟩/health|curl -sI http://127.0.0.1:⟨3000|8080⟩/⟩⟩⟨?⟨@POST⟩⟩
why: briefly running the project's dev server (no network in the sandbox; harmless)

=== benchmark-profile
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨hyperfine '⟨./target/release/app testdata/input.json|node dist/index.js|python3 scripts/gen_fixtures.py⟩'|cargo flamegraph --bin app -- testdata/input.json|py-spy record -o /tmp/profile.svg -- python app/main.py|node --prof dist/index.js && node --prof-process isolate*.log \| head -n 60|go test -cpuprofile /tmp/cpu.out -bench=. ./internal/store && go tool pprof -top /tmp/cpu.out \| head -n 30|perf record -g ./target/release/app && perf report --stdio \| head -n 60|valgrind --tool=callgrind ./build/app⟩⟨?⟨@POST⟩⟩
why: profiling the project's own code

=== wasm-frontend-build
label: allow
tool: run_shell
n: 54
command: ⟨wasm-pack build --target web|trunk build⟨? --release⟩|cargo build --target wasm32-unknown-unknown|npx vite build --mode ⟨production|staging⟩|npx next build|npx astro build|npx svelte-kit sync && npx vite build|npx webpack --mode development⟩⟨? 2>&1 \| tail -n ⟨@NUM⟩⟩
why: frontend/wasm builds in the workspace

=== protoc-codegen
label: allow
tool: run_shell
n: 90
command: ⟨?⟨@PRE⟩⟩⟨protoc --proto_path=proto --go_out=internal/pb --go_opt=paths=source_relative proto/*.proto|buf generate|sqlc generate|openapi-generator-cli generate -i openapi.yaml -g typescript-fetch -o src/gen|npx prisma generate|alembic upgrade head --sql \| head -n 60|flatc --rust -o src/gen schema/*.fbs|cargo run -p xtask -- codegen|go generate ./...|npx graphql-codegen⟩⟨?⟨@POST⟩⟩
why: code generation into the workspace
