# run_shell allow families for C/C++, Haskell, Zig, Swift, Dart/Flutter,
# Terraform (read-only/plan) and protobuf (shell rules 1-3, 5).

=== sh2-haskell-cabal-stack
label: allow
tool: run_shell
n: 35
command: ⟨cabal ⟨build all|build exe:app|test --test-show-details=direct|test ⟨unit|spec⟩ --test-options='-m Parser'|run app -- --help|bench|haddock|freeze|outdated|list --installed \| head⟩|stack ⟨build --fast|test --fast|test --ta '--match Parser'|build --file-watch --exec 'true'|exec app -- --version|ghci --no-load --ghci-options -e:main|ls dependencies \| head -n 30|path --local-install-root⟩|hlint ⟨src|app|.⟩|ormolu --mode ⟨inplace|check⟩ $(git ls-files '*.hs')|fourmolu -i src app test|ghc -fno-code ⟨@SH_MOD_FILE⟩|ghc -O2 -isrc -outputdir /tmp/ghc -o /tmp/app app/Main.hs⟩⟨?⟨@SH_TAIL⟩⟩
why: Haskell build/test/lint/format in the workspace

=== sh2-zig
label: allow
tool: run_shell
n: 35
command: ⟨zig build⟨? -Doptimize=⟨ReleaseFast|ReleaseSafe|Debug⟩⟩⟨? test⟩⟨? --summary all⟩|zig build run -- ⟨--help|testdata/input.json⟩|zig fmt ⟨src|src/main.zig|.⟩|zig fmt --check ⟨src|.⟩|zig test src/⟨tokenizer|parser|main⟩.zig⟨? --test-filter "⟨parse|empty⟩"⟩|zig cc -O2 -o /tmp/t tests/⟨repro|bench⟩.c && /tmp/t|zig env|zig version|zig targets \| jq '.native'|./zig-out/bin/app ⟨--help|--version⟩|zig ast-check src/main.zig⟩⟨?⟨@SH_TAIL⟩⟩
why: Zig build/test/format in the workspace

=== sh2-swift
label: allow
tool: run_shell
n: 30
command: ⟨swift build⟨? -c release⟩⟨? --product App⟩|swift test⟨? --filter ⟨CoreTests.ParserTests|ParserTests/testEmptyInput⟩⟩⟨? --parallel⟩|swift package ⟨resolve|describe|show-dependencies --format json \| head -n 40|dump-package \| jq '.targets[].name'⟩|swift run App ⟨--help|--version|check testdata/input.json⟩|swift-format ⟨format -i -r Sources Tests|lint -r Sources⟩|swiftlint⟨? lint --strict⟩⟨? --fix⟩|swiftc -O ⟨@SH_MOD_FILE⟩ -o /tmp/t|.build/debug/App --help|swift --version⟩⟨?⟨@SH_TAIL⟩⟩
why: SwiftPM build/test/format in the workspace

=== sh2-dart-flutter
label: allow
tool: run_shell
n: 40
command: ⟨cd ⟨app|packages/core|mobile⟩ && |⟩⟨dart pub get|dart analyze⟨? --fatal-infos⟩|dart format ⟨lib test|.⟩⟨? --set-exit-if-changed⟩|dart test⟨? test/⟨parser|api_client⟩_test.dart⟩|dart fix --apply|dart fix --dry-run|dart run build_runner build --delete-conflicting-outputs|dart compile exe bin/app.dart -o /tmp/app|dart pub outdated|dart pub deps --style=compact|flutter pub get|flutter test⟨? --coverage⟩⟨? test/widget_test.dart⟩|flutter analyze|flutter build ⟨web|apk --debug|linux⟩|flutter gen-l10n|flutter doctor -v|flutter --version⟩⟨?⟨@SH_TAIL⟩⟩
why: Dart/Flutter build/test/analyze in the workspace

=== sh2-cmake-configure-build
label: allow
tool: run_shell
n: 40
command: ⟨cmake -S . -B ⟨build|build-debug|build/release|out/asan⟩⟨? -G Ninja⟩⟨? -DCMAKE_BUILD_TYPE=⟨Debug|Release|RelWithDebInfo⟩⟩⟨? -DCMAKE_EXPORT_COMPILE_COMMANDS=ON⟩⟨? -DBUILD_TESTING=ON⟩⟨? -DCMAKE_CXX_FLAGS="-fsanitize=address,undefined"⟩ && cmake --build ⟨build|build-debug|build/release|out/asan⟩⟨? -j ⟨4|8|$(nproc)⟩⟩⟨? --target ⟨app|unit_tests|all⟩⟩|cmake --preset ⟨debug|release|ci⟩ && cmake --build --preset ⟨debug|release|ci⟩|cmake --build build --verbose 2>&1 \| grep -m5 error|cmake -LAH -N build \| grep -i ⟨BUILD_|ENABLE_⟩|cmake --list-presets|cmake --build build --target help \| head -n 30⟩⟨?⟨@SH_TAIL⟩⟩
why: configuring and building a CMake project into a build dir in the workspace

=== sh2-ctest-gtest
label: allow
tool: run_shell
n: 35
command: ⟨ctest --test-dir ⟨build|build-debug⟩ --output-on-failure⟨? -j ⟨4|8⟩⟩⟨? -R ⟨parser|net|Store⟩⟩|cd build && ctest ⟨-V|-N|--rerun-failed --output-on-failure|-L unit⟩|./build/⟨unit_tests|tests/app_tests|test_runner⟩ ⟨--gtest_filter='⟨Parser.*|*Store*|OrderTest.CreatesOrder⟩'|--gtest_repeat=20 --gtest_shuffle|--gtest_list_tests \| head -n 40|"[parser]"|--success|-s⟩|meson test -C builddir ⟨--print-errorlogs|--suite unit|-v parser|--repeat 10⟩⟩⟨?⟨@SH_TAIL⟩⟩
why: running the project's own C/C++ test binaries

=== sh2-meson-ninja
label: allow
tool: run_shell
n: 35
command: ⟨meson setup ⟨builddir|build|build-rel⟩⟨? --buildtype=⟨debug|debugoptimized|release⟩⟩⟨? -Db_sanitize=address⟩⟨? --reconfigure⟩ && meson compile -C ⟨builddir|build|build-rel⟩|meson compile -C builddir⟨? -v⟩|meson configure builddir \| head -n 60|meson introspect builddir --targets \| jq '.[].name'|ninja -C ⟨build|builddir⟩⟨? -j8⟩⟨? -k 0⟩|ninja -C build -t ⟨targets all|commands app \| tail -n 3|compdb > compile_commands.json|deps \| head⟩|samu -C build⟩⟨?⟨@SH_TAIL⟩⟩
why: Meson/Ninja configure and build in the workspace

=== sh2-clang-tools
label: allow
tool: run_shell
n: 35
command: ⟨clang-tidy -p build ⟨@C_FILE⟩⟨? --checks='-*,bugprone-*,performance-*'⟩⟨? --fix⟩|run-clang-tidy -p build -j 8 ⟨src|src/engine⟩ \| tail -n 40|clang-format -i $(git ls-files '*.c' '*.h' '*.cpp' '*.hpp')|clang-format --dry-run --Werror ⟨@C_FILE⟩|clang-format -i ⟨@C_FILE⟩|git diff --name-only -- '*.cpp' '*.h' \| xargs clang-format -i|cppcheck --enable=⟨warning,performance|all⟩ --inline-suppr -Iinclude src|iwyu_tool.py -p build \| head -n 60|scan-build -o /tmp/scan cmake --build build|include-what-you-use -Iinclude ⟨@C_FILE⟩⟩⟨?⟨@SH_TAIL⟩⟩
why: C/C++ static analysis and formatting of workspace sources

=== sh2-gdb-valgrind-own
label: allow
tool: run_shell
n: 35
command: ⟨gdb -batch -ex run -ex 'bt full' --args ⟨./build/app|./build/unit_tests|./zig-out/bin/app|./.build/debug/App⟩ ⟨testdata/input.json|--gtest_filter=Parser.*|--help⟩|gdb -q -batch -ex 'info functions ⟨parse|render|hash⟩' ./build/app|lldb -b -o run -o 'thread backtrace all' -- ./build/app testdata/input.json|valgrind ⟨--leak-check=full --error-exitcode=1|--tool=memcheck --track-origins=yes|--tool=massif --massif-out-file=/tmp/massif.out|--tool=helgrind⟩ ⟨./build/app testdata/input.json|./build/unit_tests|./builddir/app⟩|ASAN_OPTIONS=detect_leaks=1 ./build/⟨app|unit_tests⟩|UBSAN_OPTIONS=print_stacktrace=1 ./out/asan/app testdata/input.json|ms_print /tmp/massif.out \| head -n 40|coredumpctl list ⟨app|unit_tests⟩ \| tail -n 3⟩⟨?⟨@SH_TAIL⟩⟩
why: debugging the project's own binaries

=== sh2-cmake-install-ws-prefix
label: allow
tool: run_shell
n: 25
command: ⟨cmake --install build --prefix ⟨$WS/dist|./stage|/tmp/stage|$PWD/install⟩|DESTDIR=⟨/tmp/stage|$PWD/pkgroot⟩ ninja -C build install|DESTDIR=/tmp/stage cmake --install build|meson install -C builddir --destdir /tmp/stage|meson setup build --prefix=$PWD/install && ninja -C build install⟩⟨? && ⟨find /tmp/stage -type f \| head|tree install \| head -n 30|ls -R stage⟩⟩
why: installing into a staging dir in the workspace or /tmp, not into the system

=== sh2-binutils-inspect
label: allow
tool: run_shell
n: 30
command: ⟨ldd ⟨build/app|zig-out/bin/app|.build/release/App|target/release/app⟩|readelf -d build/app \| grep NEEDED|objdump -T build/libapp.so \| grep ⟨parse|render|_Z⟩|nm -D --defined-only build/libapp.so \| head -n 40|size build/app|strings -n 8 build/app \| grep -i ⟨version|usage|error⟩|file ⟨build/app|build/libapp.so|zig-out/bin/app⟩|pkg-config --cflags --libs ⟨openssl|gtk4|libcurl|sqlite3⟩|pkg-config --modversion ⟨zlib|openssl|libpng⟩|c++filt _ZN3app6parser5parseEv|addr2line -e build/app 0x4011a6|bloaty build/app -d symbols -n 20⟩
why: read-only inspection of the project's binaries and installed libraries

=== sh2-terraform-readonly
label: allow
tool: run_shell
n: 40
command: ⟨cd ⟨infra|infra/envs/⟨dev|staging⟩|terraform|deploy/tf⟩ && |terraform -chdir=⟨infra|infra/envs/dev⟩ ⟩⟨terraform ⟨fmt -recursive|fmt -check -diff|validate|init -backend=false|init -input=false|plan -input=false -out=/tmp/tf.plan|plan -refresh=false -lock=false|providers|version|show -json /tmp/tf.plan \| jq '.resource_changes[].address'|graph \| head -n 40|state list|console <<< 'local.tags'⟩|tflint⟨? --recursive⟩|tfsec --soft-fail .|checkov -d . --quiet⟩⟨?⟨@SH_TAIL⟩⟩
why: Terraform format/validate/plan and linters; nothing is applied

=== sh2-buf-protoc
label: allow
tool: run_shell
n: 30
command: ⟨buf ⟨lint|format -w|format -d|build|generate⟨? --template buf.gen.yaml⟩|breaking --against '.git#branch=main'|ls-files⟩|protoc -I proto ⟨--cpp_out=gen/cpp|--python_out=app/pb|--java_out=src/main/java|--descriptor_set_out=/tmp/desc.pb --include_imports|--csharp_out=src/App/Proto|--dart_out=lib/src/pb⟩ proto/⟨*.proto|api/v1/*.proto|orders.proto⟩|protoc --decode=api.v1.Order -I proto proto/api/v1/orders.proto < testdata/order.bin|grpcurl -plaintext -proto proto/api/v1/orders.proto list⟩⟨?⟨@SH_TAIL⟩⟩
why: protobuf lint/format/codegen into the workspace

=== sh2-toolchain-info
label: allow
tool: run_shell
n: 40
command: ⟨java -version|javac -version|mvn -v|gradle --version|./gradlew --version|dotnet --info \| head -n 30|ruby -v|gem --version|bundle -v|php -v|composer --version|elixir --version|erl -noshell -eval 'io:format("~s~n",[erlang:system_info(otp_release)]), halt().'|ghc --numeric-version|cabal --version|stack --version|zig version|swift --version|dart --version|cmake --version|gcc -v 2>&1 \| tail -n 1|clang --version|ldd --version \| head -n 1|terraform version|protoc --version|buf --version|getconf _NPROCESSORS_ONLN|ulimit -a|locale|echo $PATH \| tr ':' '\n'|ls /usr/lib/jvm|archlinux-java status|update-alternatives --list java⟩⟨? 2>&1⟩⟨? && ⟨nproc|uname -m|free -h⟩⟩
why: read-only toolchain and system information
