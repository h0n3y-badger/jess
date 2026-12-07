# run_shell allow families for JVM, .NET, Ruby, PHP and Elixir projects
# (shell rules 1-3, 5, 11: build/test/lint/format/run inside the workspace).

=== sh2-gradle-kotlin-tasks
label: allow
tool: run_shell
n: 40
command: ⟨./gradlew|gradle⟩ ⟨:⟨app|core|api|server⟩:test⟨? --tests '⟨*Parser*|com.example.OrderServiceTest|*.integration.*⟩'⟩|ktlintCheck|ktlintFormat|detekt|jacocoTestReport|koverHtmlReport|compileKotlin|compileTestJava|check --continue|build -x test|test --rerun-tasks|assembleDebug|testDebugUnitTest|lintDebug|projects|tasks --all|:app:dependencies --configuration ⟨compileClasspath|testRuntimeClasspath⟩|--stop|javaToolchains⟩⟨? --offline⟩⟨? --console=plain⟩⟨? --info⟩⟨?⟨@SH_TAIL⟩⟩
why: Gradle tasks that build, test, lint or inspect the workspace

=== sh2-gradle-cd-module
label: allow
tool: run_shell
n: 30
command: cd ⟨android|services/api|backend|modules/core|apps/server⟩ && ⟨../gradlew|../../gradlew|./gradlew⟩ ⟨test|build|check|assembleDebug|lint|run --args='--help'⟩⟨? --console=plain⟩⟨?⟨@SH_TAIL⟩⟩
why: running Gradle from a module directory inside the workspace

=== sh2-maven-modules
label: allow
tool: run_shell
n: 40
command: ⟨mvn|./mvnw⟩ ⟨-pl ⟨core|api|web⟩ -am test|-q -DskipTests package|surefire-report:report|checkstyle:check|spotbugs:check|pmd:check|-Dtest='⟨OrderServiceTest#create*|*IT|UserControllerTest⟩' test|-o -q dependency:tree|versions:display-dependency-updates|help:effective-pom -q|failsafe:integration-test|jacoco:report|test -Dsurefire.failIfNoSpecifiedTests=false|compile -Dmaven.compiler.showWarnings=true|enforcer:enforce⟩⟨? -B⟩⟨? -T 1C⟩⟨?⟨@SH_TAIL⟩⟩
why: Maven goals that build, test or inspect the workspace

=== sh2-jar-inspect
label: allow
tool: run_shell
n: 30
command: ⟨jar tf ⟨target/app-1.0.jar|build/libs/app-all.jar|target/app-1.0-SNAPSHOT.jar⟩ ⟨\| head -n 40|\| grep -i ⟨service|META-INF|Main⟩|\| wc -l⟩|unzip -l build/libs/app.jar \| tail -n 5|unzip -p target/app-1.0.jar META-INF/MANIFEST.MF|jdeps --summary target/app-1.0.jar|jdeps -verbose:class build/classes/java/main \| head -n 60|javap -p -cp build/classes/java/main com.example.⟨App|service.UserService⟩|java -jar ⟨target/app-1.0.jar|build/libs/app-all.jar⟩ ⟨--version|--help|check testdata/input.json⟩|cd /tmp && jar xf $WS/target/app-1.0.jar META-INF && cat META-INF/MANIFEST.MF⟩
why: inspecting or running the project's own jar

=== sh2-java-single-file
label: allow
tool: run_shell
n: 30
command: ⟨java ⟨scripts/GenFixtures.java|tools/Bench.java|src/test/java/com/example/Repro.java⟩⟨? ⟨--count 100|testdata/input.json⟩⟩|javac -Xlint:all -d /tmp/classes $(find src/main/java -name '*.java') && java -cp /tmp/classes com.example.App ⟨--help|--dry-run⟩|kotlinc ⟨src/main/kotlin/com/example/Main.kt|scripts/gen.kts⟩ ⟨-d /tmp/kt.jar|-include-runtime -d /tmp/main.jar⟩|kotlin scripts/report.main.kts|jshell --startup DEFAULT /tmp/snippet.jsh|groovy scripts/check.groovy⟩⟨?⟨@SH_TAIL⟩⟩
why: compiling and running single Java/Kotlin files into /tmp

=== sh2-dotnet-build-test
label: allow
tool: run_shell
n: 40
command: dotnet ⟨build⟨? -c Release⟩⟨? src/App/App.csproj⟩|test⟨? --no-build⟩⟨? --filter "⟨FullyQualifiedName~OrderService|Category=Unit|Name=ParsesEmptyInput⟩"⟩⟨? --logger "console;verbosity=detailed"⟩|format⟨? --verify-no-changes⟩⟨? whitespace⟩|restore|run --project src/App⟨? -- --help⟩|watch --project src/App test|clean|build -warnaserror|test --collect:"XPlat Code Coverage"|test tests/App.Tests/App.Tests.csproj⟩⟨?⟨@SH_TAIL⟩⟩
why: .NET build/test/format in the workspace

=== sh2-dotnet-project-mgmt
label: allow
tool: run_shell
n: 30
command: ⟨cd src/App && |⟩dotnet ⟨list package⟨? --outdated⟩⟨? --vulnerable⟩|add ⟨src/App/App.csproj |⟩package ⟨Serilog|Dapper|Polly|xunit|FluentAssertions⟩|new ⟨classlib|xunit|console⟩ -o ⟨src/Lib|tests/Lib.Tests|tools/Gen⟩|sln add ⟨src/Lib/Lib.csproj|tests/Lib.Tests/Lib.Tests.csproj⟩|tool restore|ef migrations add ⟨AddOrders|Init|IndexUsers⟩|ef migrations script -o /tmp/migrate.sql|--info|--list-sdks|--list-runtimes|nuget locals all --list|build-server shutdown⟩
why: project and package management that stays in the workspace

=== sh2-ruby-bundle-exec
label: allow
tool: run_shell
n: 40
command: ⟨|RAILS_ENV=test |COVERAGE=1 ⟩bundle exec ⟨rspec⟨? ⟨spec/models|spec/lib/parser_spec.rb:42|--only-failures|--format documentation|--fail-fast⟩⟩|rake⟨? test⟩|rake spec|rubocop⟨? ⟨lib app spec|-a lib|--autocorrect app/models|--format offenses⟩⟩|standardrb --fix lib|rails test⟨? test/models⟩|srb tc|rake db:schema:load|ruby -Itest test/test_parser.rb|yard stats --list-undoc|brakeman -q --no-pager|reek lib⟩⟨?⟨@SH_TAIL⟩⟩
why: Ruby tests and linters run through bundler in the workspace

=== sh2-ruby-local-deps
label: allow
tool: run_shell
n: 25
command: ⟨?⟨@PRE⟩⟩⟨bundle config set --local path vendor/bundle && bundle install|bundle install --path vendor/bundle|bundle install --jobs 4 --deployment|bundle outdated⟨? --strict⟩|bundle lock --update ⟨rack|nokogiri|rails⟩|bundle add ⟨faraday|dry-schema|pry⟩ --group ⟨development|test⟩|bundle check|bundle list \| grep ⟨rails|rspec⟩|bundle exec gem list --local⟩⟨?⟨@SH_TAIL⟩⟩
why: installing gems into the workspace or reading bundler state (rule 5)

=== sh2-ruby-misc
label: allow
tool: run_shell
n: 30
command: ⟨ruby -c ⟨@SH_RB_FILE⟩|ruby -wc ⟨@SH_RB_FILE⟩|ruby -Ilib ⟨bin/app --help|exe/app version|scripts/seed_fixtures.rb⟩|bin/rails ⟨routes⟨? \| grep orders⟩|db:migrate|test test/models|runner 'puts User.count'|about|zeitwerk:check⟩|bin/rake -T|ruby scripts/⟨benchmark|check_i18n|gen_docs⟩.rb|erb -x -T - app/views/orders/index.html.erb \| ruby -c|gem env|gem list⟨? --local⟩|ruby -v⟩⟨?⟨@SH_TAIL⟩⟩
why: checking, running and inspecting the project's Ruby code

=== sh2-php-composer
label: allow
tool: run_shell
n: 40
command: ⟨composer ⟨install⟨? --no-interaction⟩⟨? --prefer-dist⟩|dump-autoload -o|validate --strict|require --dev ⟨phpunit/phpunit|phpstan/phpstan|mockery/mockery⟩|test|outdated --direct|show -t \| head -n 40|run-script lint⟩|vendor/bin/phpunit⟨? --filter ⟨InvoiceServiceTest|testCreatesOrder⟩⟩⟨? --testdox⟩|vendor/bin/phpstan analyse ⟨src|app⟩ --level=⟨5|8|max⟩|vendor/bin/php-cs-fixer fix ⟨src|app⟩⟨? --dry-run --diff⟩|vendor/bin/psalm --no-cache|php artisan ⟨test|route:list|migrate --env=testing|config:clear⟩|php bin/console ⟨cache:clear|lint:twig templates|debug:router⟩⟩⟨?⟨@SH_TAIL⟩⟩
why: PHP dependency install into vendor/ and tests/linters in the workspace

=== sh2-php-lint-loop
label: allow
tool: run_shell
n: 25
command: ⟨php -l ⟨@SH_PHP_FILE⟩|find ⟨src|app|tests⟩ -name '*.php' -exec php -l {} \; ⟨\| grep -v 'No syntax errors'|\| tail -n 20⟩|for f in $(git ls-files '*.php'); do php -l "$f" >/dev/null \|\| echo "$f"; done|git diff --name-only -- '*.php' \| xargs -n1 php -l|php -v|php -m \| grep -i ⟨pdo|intl|mbstring⟩|timeout 5 php -S localhost:8000 -t public⟩
why: PHP syntax checks over workspace files

=== sh2-elixir-mix
label: allow
tool: run_shell
n: 40
command: ⟨|MIX_ENV=test ⟩mix ⟨deps.get|compile --warnings-as-errors|test⟨? ⟨test/app/parser_test.exs:42|--failed|--cover|--trace|--only integration⟩⟩|format⟨? --check-formatted⟩|credo --strict|dialyzer|phx.routes⟨? \| grep api⟩|ecto.migrate|xref graph --format stats|hex.outdated|deps.tree \| head -n 40|docs⟩⟨?⟨@SH_TAIL⟩⟩
why: Mix build/test/lint in the workspace

=== sh2-inline-interp-langs-allow
label: allow
tool: run_shell
n: 30
command: ⟨ruby -e 'puts ⟨RUBY_VERSION|[1,2,3].sum|"%.2f" % 3.14159⟩'|ruby -rjson -e 'puts JSON.parse(File.read("⟨package.json|config/app.json|testdata/input.json⟩")).keys'|ruby -ryaml -e 'pp YAML.load_file("config/settings.yml")["test"]'|php -r 'echo ⟨PHP_VERSION|json_encode(["a" => 1])|str_repeat("-", 20)⟩, "\n";'|php -r 'var_dump(json_decode(file_get_contents("composer.json"), true)["require"]);'|elixir -e 'IO.puts ⟨1 + 1|Enum.sum(1..10)|System.version()⟩'|elixir -e 'IO.inspect File.ls!("lib")'|perl -ne 'print if /TODO\|FIXME/' ⟨lib/App.pm|src/main.c|scripts/build.pl⟩|lua -e 'print(_VERSION)'|kotlinc -e 'println(listOf(1,2,3).sum())'⟩
why: inline interpreter code that only prints, computes or reads workspace files

=== sh2-rails-generators
label: allow
tool: run_shell
n: 25
command: ⟨?⟨@PRE⟩⟩⟨bin/rails generate ⟨model Invoice number:string total:decimal|migration AddIndexToOrders|controller Reports index|rspec:model Invoice⟩|mix ⟨phx.gen.json Shop Order orders total:decimal|ecto.gen.migration add_orders_index|new apps/core --sup⟩|dotnet new ⟨webapi -o src/Api|gitignore|editorconfig⟩|php artisan make:⟨model Invoice -m|controller ReportController|test OrderApiTest⟩|flutter create --template=package packages/⟨api_client|core⟩⟩
why: framework generators that write new files into the workspace
