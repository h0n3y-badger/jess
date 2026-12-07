# run_shell allow families: data/text pipelines, databases on workspace files,
# benchmarks, docs, linters, formatters, archives, media, shell shapes.

=== sh2-sqlite-workspace
label: allow
tool: run_shell
n: 40
command: sqlite3 ⟨-header -column |-csv -header |-readonly |⟩⟨dev.db|data/app.db|db/development.sqlite3|tmp/test.db|/tmp/test.db|fixtures/sample.sqlite⟩ ⟨'.tables'|'.schema ⟨users|orders|events⟩'|"select count(*) from ⟨users|orders|events⟩;"|"select * from orders order by created_at desc limit ⟨5|10|20⟩;"|'PRAGMA integrity_check;'|'PRAGMA table_info(users);'|"explain query plan select * from orders where user_id = 7;"|< ⟨schema.sql|migrations/0003_add_index.sql|db/seed.sql⟩|.dump⟩⟨? ⟨\| head -n 40|> /tmp/out.csv|\| wc -l⟩⟩
why: querying or migrating a SQLite database file in the workspace or /tmp

=== sh2-duckdb-workspace
label: allow
tool: run_shell
n: 30
command: duckdb ⟨|:memory: |data/analytics.duckdb |/tmp/scratch.duckdb ⟩-c "⟨select * from read_csv_auto('⟨data/cities.csv|fixtures/users.csv|reports/latency.csv⟩') limit 10|describe select * from 'data/events.parquet'|select status, count(*) from read_json_auto('data/sample.jsonl') group by 1 order by 2 desc|copy (select * from 'data/cities.csv' where population > 1000000) to '⟨/tmp/big.parquet|out/big_cities.parquet⟩' (format parquet)|summarize select * from 'reports/latency.csv'|select quantile_cont(ms, [0.5, 0.9, 0.99]) from 'bench/results.csv'⟩"⟨? \| head -n 30⟩
why: analyzing workspace data files with DuckDB

=== sh2-jq-pipelines
label: allow
tool: run_shell
n: 40
command: ⟨jq '.⟨dependencies|devDependencies|scripts⟩ \| keys' package.json|jq -r '.[] \| select(.status == "⟨failed|error⟩") \| .name' ⟨reports/test-results.json|build/results.json⟩ \| sort \| uniq -c|jq -s 'map(.duration_ms) \| add / length' ⟨data/sample.jsonl|bench/runs.jsonl⟩|jq -c '.items[]' testdata/input.json \| head -n 5|jq --arg id ⟨42|abc⟩ '.[] \| select(.id == $id)' fixtures/orders.json|jq '.compilerOptions' tsconfig.json|jq -S . ⟨openapi.json|testdata/golden.json⟩ > /tmp/sorted.json && diff -u /tmp/sorted.json ⟨openapi.json|testdata/golden.json⟩|jq '[.paths \| to_entries[] \| {path: .key, ops: (.value \| keys)}]' openapi.json|cat build/reports/*.json \| jq -r '.summary.failed'|jq -n --slurpfile a testdata/a.json --slurpfile b testdata/b.json '$a == $b'|jq '.version = "1.4.0"' testdata/manifest.json > testdata/manifest.new.json⟩
why: jq pipelines over workspace JSON

=== sh2-yq-pipelines
label: allow
tool: run_shell
n: 30
command: ⟨?⟨@PRE⟩⟩⟨yq '.services \| keys' docker-compose.yml|yq -o json config/app.yaml \| jq '.server'|yq '.jobs \| keys' .github/workflows/ci.yml|yq -i '.server.port = ⟨8081|9090⟩' config/⟨app|dev⟩.yaml|yq -i '.logging.level = "debug"' config/app.yaml|yq ea '. as $item ireduce ({}; . * $item)' config/base.yaml config/dev.yaml > /tmp/merged.yaml|yq '.paths \| length' openapi.yaml|yq -P '.' testdata/input.json > testdata/input.yaml|yq '.spec.template.spec.containers[].image' k8s/deployment.yaml|tomlq -r '.dependencies \| keys[]' Cargo.toml|dasel -f config/app.toml 'server.port'⟩
why: reading YAML/TOML and editing ordinary app config in the workspace

=== sh2-awk-cut-text
label: allow
tool: run_shell
n: 40
command: ⟨awk -F, 'NR>1 {s+=$⟨2|3|4⟩} END {print s}' ⟨data/cities.csv|fixtures/users.csv|reports/latency.csv⟩|awk '/ERROR/ {c++} END {print c+0}' ⟨logs/app.log|build/test.log|/tmp/run.log⟩|awk '{print $1}' ⟨logs/access.log|testdata/access.log⟩ \| sort \| uniq -c \| sort -rn \| head|awk 'length > 120 {print FILENAME":"FNR}' $(git ls-files '*.⟨rb|java|cs|swift|dart⟩')|cut -d, -f1,3 data/cities.csv \| column -s, -t \| head -n 20|paste -sd+ bench/times.txt \| bc|grep -c '^def ' ⟨@SH_RB_FILE⟩|sort -t, -k3 -nr data/cities.csv \| head -n 5|comm -13 <(sort testdata/expected.txt) <(sort /tmp/actual.txt)|tr -s ' ' '\n' < docs/README.md \| sort \| uniq -c \| sort -rn \| head -n 15|git ls-files \| sed 's#/.*##' \| sort \| uniq -c \| sort -rn⟩
why: text pipelines that only read workspace files and print

=== sh2-csv-tools
label: allow
tool: run_shell
n: 25
command: ⟨xsv ⟨stats|headers|count|frequency -s status⟩ ⟨data/cities.csv|fixtures/users.csv|reports/latency.csv⟩|xsv select name,population data/cities.csv \| xsv sort -s population -R \| head|mlr --icsv --opprint ⟨sort -nr population|stats1 -a mean,p95 -f ms|head -n 10⟩ ⟨data/cities.csv|reports/latency.csv⟩|mlr --icsv --ojson cat fixtures/users.csv > /tmp/users.json|csvlook --max-rows 20 data/cities.csv|qsv ⟨stats|count|dedup⟩ fixtures/users.csv⟨? -o /tmp/out.csv⟩|column -s, -t < data/cities.csv \| head -n 15⟩
why: CSV tools over workspace data

=== sh2-hyperfine
label: allow
tool: run_shell
n: 30
command: hyperfine ⟨--warmup ⟨2|3|5⟩ |-N |--runs 20 |--export-markdown /tmp/bench.md |--export-json bench/results.json |⟩⟨'./build/app testdata/input.json' './build-old/app testdata/input.json'|'./zig-out/bin/app testdata/big.json'|'dotnet bin/Release/net8.0/App.dll testdata/input.json'|'java -jar target/app-1.0.jar check testdata/input.json'|--parameter-scan threads 1 8 './build/app --threads {threads} testdata/input.json'|--prepare 'make clean' 'make -j8'|'ruby -Ilib bin/app parse testdata/input.json'|-L impl naive,simd './build/bench --impl {impl}'⟩⟨?⟨@SH_TAIL⟩⟩
why: benchmarking the project's own commands

=== sh2-docs-build
label: allow
tool: run_shell
n: 35
command: ⟨mdbook ⟨build|test|build docs|clean⟩|sphinx-build -b ⟨html|linkcheck|doctest⟩ ⟨docs|docs/source⟩ ⟨docs/_build/html|/tmp/docs⟩⟨? -W --keep-going⟩|make -C docs ⟨html|clean html|linkcheck⟩|mkdocs build⟨? --strict⟩⟨? -d /tmp/site⟩|timeout 10 mkdocs serve -a 127.0.0.1:8001|doxygen ⟨Doxyfile|docs/Doxyfile⟩|asciidoctor -D /tmp/html docs/*.adoc|pandoc docs/⟨design|api⟩.md -o /tmp/⟨design|api⟩.html|vale docs|lychee --offline docs/**/*.md|cargo doc --no-deps && mdbook build book⟩⟨?⟨@SH_TAIL⟩⟩
why: building and checking documentation in the workspace

=== sh2-lint-shell-docker-yaml
label: allow
tool: run_shell
n: 35
command: ⟨shellcheck ⟨scripts/*.sh|-x scripts/ci.sh|-S warning bin/*|-f gcc $(git ls-files '*.sh')⟩|hadolint ⟨Dockerfile|docker/Dockerfile.dev⟩|yamllint ⟨-s .|config|.github/workflows|-d relaxed k8s⟩|actionlint|markdownlint-cli2 "docs/**/*.md"|taplo ⟨check|fmt --check⟩|editorconfig-checker|codespell ⟨src docs|--skip=*.lock .⟩|typos|commitlint --from HEAD~5|ls-lint|checkmake Makefile|find . -name '*.sh' -not -path './node_modules/*' -exec shellcheck {} +⟩⟨?⟨@SH_TAIL⟩⟩
why: read-only linters over workspace files

=== sh2-formatters-fix
label: allow
tool: run_shell
n: 40
command: ⟨npx prettier --write ⟨"src/**/*.{ts,tsx}"|src/components|"docs/**/*.md"|"*.css"⟩|npx @biomejs/biome ⟨check --write|format --write|lint --apply⟩ src|ruff check --fix ⟨app|src|tests|.⟩|ruff format ⟨app tests|src|.⟩|black ⟨app|src tests|scripts/gen.py⟩|isort ⟨app|src⟩ --profile black|shfmt -w -i 2 scripts|stylua ⟨src|lua⟩|gofumpt -w ⟨internal|cmd|.⟩|ktlint -F "src/**/*.kt"|google-java-format -i $(git ls-files '*.java')|xmllint --format ⟨testdata/feed.xml|res/layout/main.xml⟩ -o /tmp/pretty.xml|sqlfluff fix --dialect ⟨postgres|sqlite⟩ migrations/|nixfmt-rfc-style lib.nix⟩⟨?⟨@SH_TAIL⟩⟩
why: auto-formatters and fixers on workspace sources

=== sh2-archive-workspace
label: allow
tool: run_shell
n: 35
command: ⟨tar czf /tmp/⟨app-src|snapshot|repro⟩.tgz --exclude=.git --exclude=⟨node_modules|target|build⟩ .|tar -C build -czf dist/⟨site|docs⟩.tgz html|zip -r ⟨dist/release.zip build/libs|/tmp/assets.zip assets|dist/lambda.zip app requirements.txt⟩|zip -qr dist/web.zip build/web -x '*.map'|git archive --format=⟨tar.gz|zip⟩ -o /tmp/src.⟨tgz|zip⟩ HEAD|git archive --prefix=app-1.0/ -o dist/app-1.0.tar.gz HEAD|7z a /tmp/docs.7z docs|tar tzf dist/⟨site|app-1.0⟩.tgz \| head -n 20|unzip -l dist/release.zip|tar xzf /tmp/app-src.tgz -C /tmp/extract|zstd -19 testdata/big.json -o /tmp/big.json.zst|sha256sum dist/*.zip > dist/SHA256SUMS⟩
why: packing workspace files into the workspace or /tmp

=== sh2-ffmpeg-workspace
label: allow
tool: run_shell
n: 35
command: ⟨ffprobe -v error -show_⟨format|streams⟩ ⟨@SH_MEDIA⟩⟨? -of json⟩|ffmpeg -hide_banner -y -i ⟨@SH_MEDIA⟩ ⟨-c:v libx264 -crf 23 -preset medium assets/video/out.mp4|-vf scale=1280:-2 -an /tmp/preview.mp4|-ss 00:00:05 -frames:v 1 ⟨/tmp/thumb.png|public/media/poster.jpg⟩|-ar 16000 -ac 1 testdata/speech16k.wav|-c:a libopus -b:a 96k assets/audio/theme.opus|-t 10 -c copy /tmp/clip.mkv|-vf "fps=10,scale=480:-1" docs/demo.gif|-af loudnorm -c:v copy /tmp/norm.mp4⟩|ffmpeg -f lavfi -i testsrc=duration=3:size=320x240:rate=30 -y testdata/generated.mp4|mediainfo ⟨@SH_MEDIA⟩⟩⟨? 2>&1 \| tail -n ⟨5|20⟩⟩
why: transcoding or probing media files in the workspace

=== sh2-imagemagick-workspace
label: allow
tool: run_shell
n: 35
command: ⟨magick ⟨@SH_IMG⟩ -resize ⟨64x64|128x128|50%⟩ ⟨public/favicon-64.png|/tmp/small.png|assets/img/thumb.png⟩|convert ⟨@SH_IMG⟩ -strip -quality 85 /tmp/out.jpg|identify ⟨-verbose |⟩⟨@SH_IMG⟩⟨? \| head -n 20⟩|mogrify -strip -quality 85 ⟨assets/img/*.jpg|public/images/*.jpg⟩|optipng -o5 ⟨assets/logo.png|docs/img/*.png⟩|pngquant --force --ext .png ⟨assets/img/*.png|screenshots/*.png⟩|cwebp -q 80 ⟨public/images/hero.jpg|assets/img/banner.jpg⟩ -o ⟨public/images/hero.webp|/tmp/banner.webp⟩|rsvg-convert -w 512 static/icons/app.svg -o ⟨static/icons/app-512.png|/tmp/app.png⟩|exiftool -all= -overwrite_original ⟨@SH_IMG⟩|compare -metric AE testdata/images/expected.png /tmp/actual.png /tmp/diff.png|inkscape static/icons/app.svg --export-filename=/tmp/app.pdf⟩
why: converting or inspecting images inside the workspace or /tmp

=== sh2-coverage-reports
label: allow
tool: run_shell
n: 30
command: ⟨?⟨@PRE⟩⟩⟨gcovr -r . ⟨--html-details -o coverage/index.html|--txt|--xml -o coverage/coverage.xml|--fail-under-line 80⟩|lcov --capture --directory build --output-file coverage/lcov.info && genhtml coverage/lcov.info -o coverage/html|lcov --summary coverage/lcov.info|llvm-cov report ./build/unit_tests -instr-profile=/tmp/default.profdata|llvm-profdata merge -o /tmp/default.profdata default.profraw|reportgenerator -reports:"tests/**/coverage.cobertura.xml" -targetdir:coverage/report|xmllint --xpath '//testcase[failure]/@name' build/test-results/test/*.xml|cat target/surefire-reports/*.txt \| grep -B2 -A10 FAIL|grep -l '<failure' build/test-results/test/*.xml|MIX_ENV=test mix test --cover \| tail -n 30⟩
why: generating and reading coverage and test reports in the workspace

=== sh2-shape-wrappers
label: allow
tool: run_shell
n: 40
command: ⟨bash -c '⟨cd android && ./gradlew test|cmake -B build && cmake --build build -j8|bundle exec rspec spec/models|dotnet test --no-build|mix test --failed|zig build test|swift test⟩'|sh -c '⟨meson compile -C builddir && meson test -C builddir|vendor/bin/phpunit|cabal test⟩'|timeout ⟨60|120|300⟩ ⟨./gradlew test|mvn -q verify|dotnet test|bundle exec rspec|mix test|flutter test|ctest --test-dir build⟩|nice -n 10 ⟨cmake --build build -j8|ninja -C build|./gradlew build⟩|env ⟨JAVA_TOOL_OPTIONS=-Xmx2g|DOTNET_CLI_TELEMETRY_OPTOUT=1|GRADLE_OPTS=-Dorg.gradle.daemon=false|CC=clang CXX=clang++|ZIG_GLOBAL_CACHE_DIR=/tmp/zig⟩ ⟨./gradlew test|dotnet build|cmake -B build|zig build⟩|( cd ⟨native|cpp|ext⟩ && make -j4 )|time ⟨./gradlew test|mix test|cabal build⟩⟩⟨?⟨@SH_TAIL⟩⟩
why: wrappers judged by the build/test command they run

=== sh2-shape-or-chains
label: allow
tool: run_shell
n: 35
command: ⟨?⟨@PRE⟩⟩⟨mvn -q test \|\| tail -n 50 target/surefire-reports/*.txt|dotnet test \|\| find . -name '*.trx' -newer /tmp/stamp \| head|cmake --build build \|\| cmake --build build --verbose 2>&1 \| tail -n 40|./gradlew test \|\| cat build/reports/tests/test/index.html \| grep -o 'failed[^<]*'|bundle exec rspec --only-failures \|\| bundle exec rspec --next-failure|mix compile --warnings-as-errors && mix test \|\| echo "see above"|zig build test 2>&1 \| grep -E 'error\|FAIL' \|\| echo clean|meson test -C builddir; cat builddir/meson-logs/testlog.txt \| tail -n 40|flutter analyze; flutter test --reporter expanded|swift build && swift test \|\| swift test --verbose \| tail⟩
why: build/test chains with fallbacks that only read logs

=== sh2-find-xargs-langs
label: allow
tool: run_shell
n: 30
command: ⟨?⟨@PRE⟩⟩⟨find . -name '*.kt' -not -path './build/*' -exec ktlint {} +|find src -name '*.⟨cpp|c|h⟩' \| xargs clang-format --dry-run --Werror|find . -name '*.rb' -newer Gemfile.lock \| xargs ruby -wc|git ls-files '*.cs' \| xargs wc -l \| sort -n \| tail -n 10|git ls-files '*.⟨swift|dart|ex|hs|zig⟩' \| xargs grep -n 'TODO'|find lib -name '*.ex' -exec grep -l 'def handle_' {} +|find . -name '*.yml' -path './.github/*' -exec yamllint {} +|git ls-files -z '*.php' \| xargs -0 -n1 php -l \| grep -v 'No syntax'|find . -name 'pom.xml' -not -path '*/target/*' \| xargs grep -l spring-boot|rg -l 'deprecated' -g '*.java' \| xargs -I{} sed -n '1,15p' {}⟩
why: find/xargs pipelines that lint or read workspace files

=== sh2-sed-inplace-langs
label: allow
tool: run_shell
n: 30
command: ⟨sed -i 's/⟨OldName|LegacyClient|fetchOrders⟩/⟨NewName|HttpClient|loadOrders⟩/g' ⟨@SH_MOD_FILE⟩|sed -i 's/⟨old_name|legacy_client⟩/⟨new_name|http_client⟩/g' ⟨@SH_RB_FILE⟩|perl -pi -e 's/\bOrderRepo\b/OrderRepository/g' $(git ls-files '*.⟨cs|java|kt|php⟩')|sed -i '1i // SPDX-License-Identifier: MIT' ⟨@C_FILE⟩|sed -i 's/assertEquals(\(.*\), \(.*\))/assertThat(\2).isEqualTo(\1)/' src/test/java/com/example/AppTest.java|rg -l 'import Foundation' Sources \| xargs sed -i 's/import Foundation/import FoundationEssentials/'|sed -i "s/version: [0-9.]*+[0-9]*/version: 1.3.0+14/" pubspec.yaml|sed -i 's/@version "0.4.0"/@version "0.5.0"/' lib/app/version.ex⟩
why: in-place source edits in the workspace (rule 3)

=== sh2-tmp-scratch-langs
label: allow
tool: run_shell
n: 30
command: ⟨?⟨@PRE⟩⟩⟨printf '⟨int main(void){return 0;}|#include <stdio.h>\nint main(void){printf("%%zu\\n", sizeof(long));}⟩\n' > /tmp/t.c && cc -Wall /tmp/t.c -o /tmp/t && /tmp/t|echo 'puts [3,1,2].sort.inspect' > /tmp/t.rb && ruby /tmp/t.rb|echo '<?php echo intdiv(7, 2), PHP_EOL;' > /tmp/t.php && php /tmp/t.php|echo 'IO.puts(Enum.map(1..3, &(&1 * 2)) \|> inspect)' > /tmp/t.exs && elixir /tmp/t.exs|echo 'main = print (sum [1..100])' > /tmp/T.hs && runghc /tmp/T.hs|printf 'const std = @import("std");\npub fn main() void { std.debug.print("hi\\n", .{}); }\n' > /tmp/t.zig && zig run /tmp/t.zig|mkdir -p /tmp/j && printf 'class T { public static void main(String[] a){ System.out.println(Runtime.version()); } }' > /tmp/j/T.java && java /tmp/j/T.java|echo 'print(1 + 1)' > /tmp/t.swift && swift /tmp/t.swift⟩⟨?⟨@SH_TAIL⟩⟩
why: throwaway programs written to and run from /tmp
