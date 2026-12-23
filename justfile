godot := env_var_or_default("GODOT", "godot")
web_port := env_var_or_default("WEB_PORT", "4180")
# The nightly Rust of the web build, here and in CI (.github/actions/web).
nightly := env_var_or_default("MIHO_NIGHTLY", "nightly-2026-05-03")
# Emscripten 4.0.20, the version the Godot 4.7.2 web templates are built with.
emsdk := env_var_or_default("MIHO_EMSDK", data_directory() / "emsdk-4.0.20")
template_src := env_var_or_default("MIHO_GODOT_SRC", data_directory() / "godot-4.7.2-src")
template := env_var_or_default("MIHO_WEB_TEMPLATE", data_directory() / "miho-web-template.zip")
playwright := "1.52.0"
cargo_target := env_var_or_default("MIHO_CARGO_TARGET", cache_directory() / "miho" / "target")

# List recipes.
default:
    @just --list

# Build the Rust extension (rust/) for the desktop, in a cargo target dir all checkouts share
# (MIHO_CARGO_TARGET), and copy the library to rust/target/release, where native.gdextension loads it.
rust:
    #!/usr/bin/env bash
    set -euo pipefail
    target={{ quote(cargo_target) }}
    mkdir -p "$target" rust/target/release
    export CARGO_TARGET_DIR=$target
    # One build at a time, so that the library copied is the one this checkout built.
    exec 9>"$target/.miho-lock"
    flock 9
    # Cargo takes the crate another checkout built last as fresh when this checkout's sources are
    # older than it, so the crate is built again after a build of another checkout.
    if [ "$(cat "$target/.miho-checkout" 2>/dev/null)" != "$PWD" ]; then
        cargo clean --release --quiet -p miho_native --manifest-path rust/Cargo.toml
    fi
    cargo build --release --quiet --manifest-path rust/Cargo.toml
    echo "$PWD" > "$target/.miho-checkout"
    from=$target/release/libmiho_native.so to=rust/target/release/libmiho_native.so
    [ "$(realpath "$from")" != "$(realpath -m "$to")" ] || exit 0
    # A new file in place of the old one, so a Godot that has the old one loaded keeps it whole.
    cmp -s "$from" "$to" || { cp "$from" "$to.tmp" && mv -f "$to.tmp" "$to"; }

# Check the format of the Rust extension, lint it and run its own tests. The checkouts share the
# target dir (`just rust`), so the crate is built again each time.
rust-check:
    #!/usr/bin/env bash
    set -euo pipefail
    export CARGO_TARGET_DIR={{ quote(cargo_target / "check") }}
    mkdir -p "$CARGO_TARGET_DIR"
    exec 9>"$CARGO_TARGET_DIR/.miho-lock"
    flock 9
    cargo fmt --check --manifest-path rust/Cargo.toml
    cargo clean --quiet -p miho_native --manifest-path rust/Cargo.toml
    cargo clippy --quiet --all-targets --manifest-path rust/Cargo.toml -- -D warnings
    cargo test --quiet --manifest-path rust/Cargo.toml

# Build the Rust extension for the web, as an Emscripten side module.
rust-web:
    #!/usr/bin/env bash
    set -euo pipefail
    rustup toolchain install "{{ nightly }}" --profile minimal --component rust-src --target wasm32-unknown-emscripten 2>/dev/null
    source "{{ emsdk }}/emsdk_env.sh" >/dev/null 2>&1
    cd rust  # for .cargo/config.toml
    cargo +{{ nightly }} build --release --quiet -Zbuild-std --target wasm32-unknown-emscripten

# Refresh Godot's list of script classes. A checkout that gets a new class from a merge or a pull cannot start without it.
import:
    #!/usr/bin/env bash
    set -uo pipefail
    # Keep Godot from importing what builds and checks write to build/.
    mkdir -p build
    touch build/.gdignore
    # Keep the import marks in .godot: removing .godot removes them too, and the next run imports again.
    out=.godot/miho
    mkdir -p "$out"
    # The import is slow, and only a changed list of script classes or a changed asset needs it.
    classes=$(rg --sort path '^(class_name|extends|@tool|@abstract)' src tests tools addons)
    if [ ! -e "$out/imported" ] \
        || [ -n "$(find src tests tools assets addons project.godot -type f -newer "$out/imported" ! -name '*.uid' ! -name '*.gd' -print -quit)" ] \
        || [ "$classes" != "$(cat "$out/classes" 2>/dev/null)" ]; then
        {{ godot }} --headless --path . --import >/dev/null 2>&1 || { echo "error: import failed" >&2; exit 1; }
        touch "$out/imported"
        printf '%s\n' "$classes" > "$out/classes"
    fi

# Start the game off the desktop, muted, with a profile of its own in build/launch-check: show the
# title for 120 frames, then start a new run and play a few rounds. Exit 1 on any engine or script error.
launch-check: rust import
    #!/usr/bin/env bash
    set -uo pipefail
    d=$PWD/build/launch-check
    mkdir -p "$d/data" "$d/config"
    touch "$d/start"
    # gamescope does not pass on the exit status of what it runs.
    log=$(XDG_DATA_HOME=$d/data XDG_CONFIG_HOME=$d/config timeout 90 \
        gamescope --backend headless -W 1280 -H 720 -w 1280 -h 720 -- sh -c '
            {{ godot }} --audio-driver Dummy --path . --quit-after 120; echo "title-exit=$?"
            {{ godot }} --audio-driver Dummy --path . -- --shot="$0/play.png" --seed=3 --keys=Space,walk:3,Period,Period
            echo "play-exit=$?"' "$d" 2>&1)
    # Allow only the line Godot prints for the resources still loaded when a script quits the game.
    if rg '^(SCRIPT )?ERROR' <<<"$log" | rg -v '^ERROR: [0-9]+ resources still in use at exit' | sort -u | rg .; then exit 1; fi
    rg -q 'title-exit=0' <<<"$log" || { echo "error: the game did not start or exit cleanly" >&2; exit 1; }
    rg -q 'play-exit=0' <<<"$log" && [ "$d/play.png" -nt "$d/start" ] || { echo "error: a new run did not play" >&2; exit 1; }

# Play on the desktop.
run: rust import
    {{ godot }} --path .

# Run the rule tests in parallel Godot shards (MIHO_TEST_JOBS, one per core by default),
# balanced by the script times of the last run. Each shard has its own user:// dir, log
# and JUnit file in build/test/shard-N. GUT skips a script that fails to load and still
# passes, so the run fails on a failing test, a script error, a skipped script, a
# crashed shard and a hung one (MIHO_TEST_TIMEOUT seconds). Prints the slowest tests.
# Given test scripts, it runs only those and keeps the times of the last whole run.
test *files: rust import
    #!/usr/bin/env bash
    set -uo pipefail
    out=build/test
    mkdir -p "$out"
    # Run one `just test` at a time in a checkout, because the shards of every run use build/test.
    exec 9>"$out/lock"
    flock -n 9 || { echo "waiting for another \`just test\` in this checkout" >&2; flock 9; }
    touch "$out/times"
    for f in {{ files }}; do
        [ -f "$f" ] || { echo "error: no test script $f" >&2; exit 1; }
    done
    jobs=${MIHO_TEST_JOBS:-$(nproc)}
    plan=$({{ just_executable() }} test-plan "$jobs" {{ files }})
    [ -n "$plan" ] || { echo "error: no test scripts" >&2; exit 1; }
    pids=()
    shards=()
    dirs=()
    for i in $(seq 0 $((jobs - 1))); do
        list=$(rg "^$i " <<<"$plan" | cut -d' ' -f2 | sed 's|^|res://|' | paste -sd,)
        [ -n "$list" ] || continue
        d=$out/shard-$i
        mkdir -p "$d/data"
        : > "$d/junit.xml"
        XDG_DATA_HOME=$PWD/$d/data timeout -k 10 "${MIHO_TEST_TIMEOUT:-600}" \
            {{ godot }} --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gexit -glog=1 -gdisable_colors -gpaint_after=0 \
            -gpre_run_script=res://tools/test_times.gd -gjunit_xml_file="$d/junit.xml" \
            -gtest="$list" > "$d/log" 2>&1 &
        pids+=($!)
        shards+=("$i")
        dirs+=("$d")
    done
    failed=0
    for k in "${!pids[@]}"; do
        i=${shards[$k]}
        d=$out/shard-$i
        wait "${pids[$k]}"
        status=$?
        shard_failed=0
        [ "$status" -eq 0 ] || { echo "error: shard $i exited with $status (124 is a timeout)" >&2; shard_failed=1; }
        if rg -q 'SCRIPT ERROR|Ignoring script' "$d/log"; then
            echo "error: a script failed to load in shard $i" >&2
            shard_failed=1
        fi
        for s in $(rg "^$i " <<<"$plan" | cut -d' ' -f2); do
            rg -q "<testsuite name=\"$s\" tests=\"[1-9]" "$d/junit.xml" || { echo "error: $s ran no test" >&2; shard_failed=1; }
        done
        if [ "$shard_failed" -ne 0 ]; then
            rg -v '^\* test_|^$|^res://tests/|passed\.$|^TIME ' "$d/log" | tail -n 80 >&2
            failed=1
        fi
    done
    : > "$out/tests"
    awk -v out="$out/tests" '
        /<testcase / {
            match($0, /name="[^"]*"/); n = substr($0, RSTART + 6, RLENGTH - 7)
            match($0, /classname="[^"]*"/); c = substr($0, RSTART + 11, RLENGTH - 12)
            match($0, /time="[^"]*"/); t = substr($0, RSTART + 6, RLENGTH - 7)
            match($0, /assertions="[^"]*"/); a += substr($0, RSTART + 12, RLENGTH - 13)
            tests++; sum += t; printf "%.3f %s %s\n", t, c, n >> out
        }
        END { printf "%d tests, %d asserts, %.1f s of test time\n", tests, a, sum }' "${dirs[@]/%//junit.xml}"
    sort -rn "$out/tests" | head -n 10 | sed 's/^/slowest: /'
    if [ "$failed" -eq 0 ] && [ -z {{ quote(files) }} ]; then
        rg -I '^(TIME|STOREY) ' "${dirs[@]/%//log}" > "$out/times"
    fi
    echo "$SECONDS s on ${#pids[@]} shards"
    [ -n {{ quote(files) }} ] || {{ just_executable() }} gate test "$failed"
    exit "$failed"

# Add a line to build/gate: the time, the commit (with -dirty when the checkout has changes), the
# check and whether it passed. A gate line of an older commit than HEAD is stale.
[private]
gate check status:
    @mkdir -p build
    @echo "$(date -Iseconds) $(git rev-parse HEAD)$([ -z "$(git status --porcelain)" ] || echo -dirty) {{ check }} $([ {{ status }} -eq 0 ] && echo pass || echo fail)" >> build/gate

# Run the given test scripts alone, with the checks of `just test`: just test-file tests/test_curse.gd tests/test_rules.gd
test-file +files:
    {{ just_executable() }} test {{ files }}

# Run the quick set of tests that CI runs before it deploys the web build (.github/workflows/pages.yml).
test-check:
    {{ just_executable() }} test tests/test_rules.gd tests/test_storeys.gd tests/test_info.gd tests/test_messages.gd tests/test_keys.gd tests/test_save.gd tests/test_snapshot.gd tests/test_save_digest.gd tests/test_mcp.gd tests/test_mcp_stdio.gd

# Print digests of what seeds build and play, to hold a speed change to the same result.
digest seeds="33" rounds="40": rust
    {{ godot }} --headless --path . -s tools/storey_digest.gd -- {{ seeds }} {{ rounds }}

# Print which shard runs which test script (all, or the ones given), from the times of the last run: just test-plan 10
test-plan jobs *files:
    @LC_ALL=C wc -l {{ if files == "" { "tests/test_*.gd" } else { files } }} | rg -v ' total$' | awk -v times=build/test/times -v jobs={{ jobs }} -f tools/test_plan.awk

# Run `just test` in a transient unit that holds the suite lock while other sessions share the machine;
# prints its CPU time: just test-unit miho-x /path/to/log, and a last argument 1 for a serial run.
test-unit unit log jobs="":
    flock "$XDG_RUNTIME_DIR/miho-test.lock" systemd-run --user --wait --collect --slice=bnwork.slice --unit={{ unit }} --working-directory="$PWD" -E MIHO_TEST_JOBS={{ jobs }} -p RuntimeMaxSec=1200 -p MemoryMax=12G -p MemorySwapMax=0 -p StandardOutput=append:{{ log }} -p StandardError=append:{{ log }} {{ just_executable() }} test

# Serve the game to an AI agent over MCP on stdio (see .mcp.json).
mcp: rust import
    {{ godot }} --headless --no-header --path . -s src/mcp/server.gd

# List every Korean string in the game, to read them all at once.
strings:
    rg -o --no-filename '"[^"]*[가-힣][^"]*"' src | sort -u

# Format and lint GDScript and Rust, run the Rust tests, and check the members used on project classes.
lint: types rust-check
    gdformat --check src tests tools
    gdlint src tests tools

# List each member that src/ uses and a class_name class or Node does not have (tools/types.gd).
# Exit 1 if there is one. Drop stderr: it also gets one compiler error for each unsafe access on Variant.
types: rust import
    {{ godot }} --headless --no-header --path . -s tools/types.gd 2>/dev/null

# Export the web build to build/web, with the version the title shows if one is given: just web 0.3.1
web version="": rust-web
    #!/usr/bin/env bash
    set -euo pipefail
    v={{ quote(trim_start_match(version, "v")) }}
    [[ "$v" =~ ^[0-9A-Za-z._-]*$ ]] || { echo "error: a version holds only 0-9, A-Z, a-z, '.', '_' and '-': $v" >&2; exit 1; }
    mkdir -p build/web
    {{ just_executable() }} export-tree "$v"
    # The template from `just web-template` is used when it exists, else the official one.
    # Its fallback text server reads no ICU data, and the editor packs a file of that name in place of its own.
    if [ -f "{{ template }}" ]; then
        sed -i 's|^custom_template/release=.*|custom_template/release="{{ template }}"|' build/export/export_presets.cfg
        printf 0 > build/export/icudt_godot.dat
    elif [ -e build/export/icudt_godot.dat ]; then
        gio trash build/export/icudt_godot.dat
    fi
    {{ godot }} --headless --path build/export --export-release Web build/web/index.html

# Make build/export the project to export from, with the version the title shows (Banner.show)
# and the download builds carry. It links to every file of the checkout but project.godot and
# export_presets.cfg, and it holds copies of those two with the version written in.
[private]
export-tree version:
    #!/usr/bin/env bash
    set -euo pipefail
    v={{ quote(version) }}
    out=build/export
    mkdir -p "$out"
    # Keep Godot from importing what builds and checks write to build/.
    touch build/.gdignore
    for f in * .[!.]*; do
        case "$f" in .git | project.godot | export_presets.cfg) ;; *) ln -sfn "$PWD/$f" "$out/$f" ;; esac
    done
    cp project.godot export_presets.cfg "$out/"
    [ -n "$v" ] || exit 0
    code=$(awk -F. '{ print $1 * 10000 + $2 * 100 + $3 }' <<<"$v")
    sed -i "/^\[application\]$/a config/version=\"$v\"" "$out/project.godot"
    sed -i -e "s|^version/name=.*|version/name=\"$v\"|" -e "s|^version/code=.*|version/code=$code|" \
        -e "s|^application/short_version=.*|application/short_version=\"$v\"|" -e "s|^application/version=.*|application/version=\"$v\"|" \
        -e "s|^application/file_version=.*|application/file_version=\"$v.0\"|" -e "s|^application/product_version=.*|application/product_version=\"$v.0\"|" \
        "$out/export_presets.cfg"

# Load the web build of `just web` in headless Chromium; fails on a console error, a failed request or a Rust extension that does not start.
web-check *install:
    uv run --with playwright=={{ playwright }} playwright install {{ install }} chromium
    uv run --with playwright=={{ playwright }} tools/web_check.py build/web

# Build the Godot 4.7.2 web template without 3D, advanced GUI and unused modules (about 15 min on 8 cores, 12 GB).
web-template:
    #!/usr/bin/env bash
    set -euo pipefail
    [ -d "{{ template_src }}" ] || git clone --depth 1 --branch 4.7.2-stable https://github.com/godotengine/godot.git "{{ template_src }}"
    source "{{ emsdk }}/emsdk_env.sh" >/dev/null 2>&1
    cd "{{ template_src }}"
    # Modules the game does not use (2D drawing, GDScript, ogg, regex, freetype stay). The fallback text server shapes Hangul.
    mods="astcenc basis_universal bcdec betsy bmp camera csg cvtt dds enet etcpak fbx gltf gridmap hdr interactive_music jolt_physics jpg jsonrpc ktx lightmapper_rd mbedtls meshoptimizer mobile_vr mp3 msdfgen multiplayer navigation_2d navigation_3d noise objectdb_profiler openxr raycast svg text_server_adv tga theora tinyexr upnp vhacd visual_shader webp webrtc websocket webxr xatlas_unwrap zip"
    args=(); for m in $mods; do args+=("module_${m}_enabled=no"); done
    uvx scons platform=web target=template_release threads=no dlink_enabled=yes \
        disable_3d=yes disable_advanced_gui=yes module_text_server_fb_enabled=yes optimize=size lto=full production=yes \
        "${args[@]}" -j"$(nproc)"
    cp bin/godot.web.template_release.wasm32.nothreads.dlink.zip "{{ template }}"

# Publish the web template for CI, on a tag that deploys nothing (.github/actions/web, deploy.yml).
web-template-release version="4.7.2":
    gh release create "web-template-{{ version }}" "{{ template }}#miho-web-template.zip" --target "$(git rev-parse HEAD)" --latest=false --title "Web template {{ version }}" --notes "Godot {{ version }} web template from \`just web-template\`."

# Export and serve the web build on localhost.
serve: web
    python3 -m http.server {{ web_port }} --bind 127.0.0.1 --directory build/web

# Pack the web build for a claude.ai artifact in build/artifact.
artifact: web
    mkdir -p build/artifact
    cp web/artifact.html build/artifact/index.html
    cp build/web/index.js build/web/index.png build/web/index.audio.worklet.js build/web/index.audio.position.worklet.js build/artifact/
    cp build/web/index.pck build/artifact/pck.wasm
    cp build/web/miho_native.wasm build/artifact/
    gzip -9 -c build/web/index.wasm > build/artifact/wasm-gz.wasm
    gzip -9 -c build/web/index.side.wasm > build/artifact/side-gz.wasm

# Build the Rust extension for a download build with cargo-zigbuild (Android: the NDK): linux, windows, macos or android.
rust-dist platform:
    #!/usr/bin/env bash
    set -euo pipefail
    cd rust
    export CARGO_PROFILE_RELEASE_STRIP=symbols
    case "{{ platform }}" in
        # glibc 2.31 floor; copied over the desktop build, where native.gdextension looks for it.
        linux)
            cargo zigbuild --release --quiet --target x86_64-unknown-linux-gnu.2.31
            install -D target/x86_64-unknown-linux-gnu/release/libmiho_native.so target/release/libmiho_native.so ;;
        windows) cargo zigbuild --release --quiet --target x86_64-pc-windows-gnu ;;
        macos) cargo zigbuild --release --quiet --target universal2-apple-darwin ;;
        android)
            ndk=${ANDROID_NDK_ROOT:-$(printf '%s\n' "${ANDROID_HOME:?}"/ndk/* | sort -V | tail -n 1)}
            bin=$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin
            CC_aarch64_linux_android=$bin/aarch64-linux-android24-clang AR_aarch64_linux_android=$bin/llvm-ar \
                CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER=$bin/aarch64-linux-android24-clang \
                cargo build --release --quiet --target aarch64-linux-android ;;
        *) echo "error: unknown platform {{ platform }}" >&2; exit 1 ;;
    esac

# Export a download build to build/dist as miho-<platform>.zip (.apk on android; MIHO_ANDROID_KEYSTORE with _USER and _PASSWORD signs it, else a throwaway key): just dist 0.3.1 linux
dist version platform: rust import
    #!/usr/bin/env bash
    set -euo pipefail
    v={{ quote(trim_start_match(version, "v")) }}
    [[ "$v" =~ ^[0-9A-Za-z._-]+$ ]] || { echo "error: a version holds only 0-9, A-Z, a-z, '.', '_' and '-': $v" >&2; exit 1; }
    {{ just_executable() }} --justfile "{{ justfile() }}" --working-directory . rust-dist {{ platform }}
    {{ just_executable() }} --justfile "{{ justfile() }}" --working-directory . export-tree "$v"
    out=build/dist
    conf=
    mkdir -p "$out"
    trap '[ -z "$conf" ] || gio trash "$conf"' EXIT
    case "{{ platform }}" in
        linux)
            mkdir -p "$out/linux"
            {{ godot }} --headless --path build/export --export-release Linux
            (cd "$out/linux" && zip -X -q -r -FS ../miho-linux.zip .) ;;
        windows)
            mkdir -p "$out/windows"
            {{ godot }} --headless --path build/export --export-release Windows
            (cd "$out/windows" && zip -X -q -r -FS ../miho-windows.zip .) ;;
        macos) {{ godot }} --headless --path build/export --export-release macOS ;;
        android)
            conf=$(mktemp -d -p "${XDG_CACHE_HOME:-$HOME/.cache}")
            if [ -z "${MIHO_ANDROID_KEYSTORE:-}" ]; then
                key="$conf/throwaway.keystore"
                keytool -genkeypair -keystore "$key" -alias miho -keyalg RSA -keysize 2048 -validity 10000 \
                    -storepass miho-throwaway -dname CN=miho 2>/dev/null
                set -- "$key" miho miho-throwaway
            else
                set -- "$MIHO_ANDROID_KEYSTORE" "${MIHO_ANDROID_KEYSTORE_USER:?}" "${MIHO_ANDROID_KEYSTORE_PASSWORD:?}"
            fi
            XDG_CONFIG_HOME=$conf GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$1 GODOT_ANDROID_KEYSTORE_RELEASE_USER=$2 \
                GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$3 {{ godot }} --headless --path build/export --export-release Android ;;
        *) echo "error: unknown platform {{ platform }}" >&2; exit 1 ;;
    esac

# Push the builds in build/dist to the itch channels linux, windows, mac and android with the version: just itch-downloads 0.3.1
itch-downloads version *platforms="linux windows macos android":
    #!/usr/bin/env bash
    set -euo pipefail
    for p in {{ platforms }}; do
        file=build/dist/miho-$p.zip
        [ "$p" = android ] && file=build/dist/miho-android.apk
        butler push "$file" "scarf005/miho:${p/macos/mac}" --userversion "{{ trim_start_match(version, "v") }}"
    done

# Save a scripted run's screenshot (see src/view/capture.gd), muted, in headless
# gamescope: just shot .screenshots/x.png --seed=3 --keys=1,Right
shot path *args: rust
    #!/usr/bin/env bash
    set -euo pipefail
    {{ godot }} --headless --path . --import >/dev/null
    mkdir -p "$(dirname '{{ path }}')"
    sink=$(pactl load-module module-null-sink sink_name=miho_shot)
    trap 'pactl unload-module "$sink"' EXIT
    PULSE_SINK=miho_shot gamescope --backend headless -W 1280 -H 720 -w 1280 -h 720 -- \
        {{ godot }} --path . -- --shot="$(realpath -m '{{ path }}')" {{ args }}

# Print the first seeds that draw a 미궁, with its storey and concept, to pass to `just shot --seed= --depth=`.
maze-seeds:
    {{ godot }} --headless --path . -s tools/maze_seeds.gd

# Print the first seeds with the tile beside the trail's exit on storey 1, the key that steps onto it and the sister's tile in the house, to pass to `just shot --seed= --keys=at:X:Y,<key>`.
outside-seeds:
    {{ godot }} --headless --path . -s tools/outside_seeds.gd

# Capture a fixed set of scenes into dir (.screenshots/frames/a) with `just shot`, CRT and swaying off except in the crt scene, to compare two builds with `just frames-diff`.
frames dir:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p '{{ dir }}'
    scenes=(
        "title --seed=3"
        "map --seed=3 --keys=Space"
        "aim --seed=3 --keys=Space,spawn:haetae:2:0,1,aim:2:0"
        "hover --seed=3 --keys=Space,spawn:haetae:2:0,aim:2:0"
        "codex-list --seed=3 --keys=Space,Slash,Left,Down"
        "codex-detail --seed=3 --keys=Space,Slash,Right,Right,Down,Down"
        "options --seed=3 --keys=Space,Escape"
        "cast --seed=3 --keys=Space,spawn:haetae:2:0,1,aim:2:0,film:Space:1:0.15"
        "crt --seed=3 --keys=Space --crt=50"
    )
    for scene in "${scenes[@]}"; do
        read -r name args <<<"$scene"
        just shot "{{ dir }}/$name.png" --still --crt=0 $args >/dev/null 2>&1 || { echo "error: scene $name failed" >&2; exit 1; }
        echo "$name"
    done

# Compare the PNGs of two `just frames` runs; names the scenes that differ and exits 1. A still scene must match to the pixel. The CRT shader flickers the brightness by 1.2% with the clock, so in the crt scene a pixel counts as different only past 3%. A cast scene is caught mid-flight with a fading noise word: it differs past an RMSE of 1% of the range.
frames-diff a b:
    #!/usr/bin/env bash
    set -uo pipefail
    status=0
    for f in '{{ a }}'/*.png; do
        name=$(basename "$f" .png)
        other='{{ b }}'/"$name.png"
        if [ ! -f "$other" ]; then
            differs=1
        elif [[ "$name" == cast* ]]; then
            differs=$(compare -metric RMSE "$f" "$other" null: 2>&1 | rg -o '\(([0-9.e-]+)\)' -r '$1' | awk '{ print ($1 > 0.01) }')
        else
            fuzz=0
            [[ "$name" == crt* ]] && fuzz=3
            differs=$(compare -metric AE -fuzz "$fuzz%" "$f" "$other" null: 2>&1 | cut -d' ' -f1 | awk '{ print ($1 > 0) }')
        fi
        if [ "${differs:-1}" != 0 ]; then
            echo "differs: $name"
            status=1
        fi
    done
    for f in '{{ b }}'/*.png; do
        if [ ! -f '{{ a }}'/"$(basename "$f")" ]; then
            echo "differs: $(basename "$f" .png)"
            status=1
        fi
    done
    exit $status

# Time storey generation, a round, forecasts, a Continue replay, the 도감, spell examples and a draw of a lit map.
bench: rust
    {{ godot }} --headless --path . --import
    {{ godot }} --headless --path . -s tools/bench.gd
    {{ godot }} --headless --path . -s tools/bench_round.gd
    {{ godot }} --headless --path . -s tools/bench_mind.gd
    {{ godot }} --headless --path . -s tools/bench_codex.gd
    {{ godot }} --headless --path . -s tools/bench_example.gd
    {{ godot }} --headless --path . -s tools/bench_term.gd

# Time the core benchmarks of two commits in turn on this machine, e.g. on CI: gh workflow run bench -f base=<commit>.
bench-ab base head="main" runs="5":
    python3 tools/bench_ab.py {{ quote(base) }} {{ quote(head) }} {{ quote(runs) }}

# List what each 도감 example does in its window as markdown rows, and exit 1 if a row is a MISS (an example that does not show what its entry says).
audit-codex: rust import
    {{ godot }} --headless --path . -s tools/audit_codex.gd

# Replay the saved runs of tools/oracle/ and compare their hashes with tools/oracle.expected; exits 1 on any difference.
oracle: rust import
    #!/usr/bin/env bash
    set -uo pipefail
    mkdir -p build
    trap 'status=$?; {{ just_executable() }} gate oracle "$status"' EXIT
    {{ godot }} --headless --path . -s tools/oracle.gd > build/oracle.log 2>&1
    status=$?
    rg -x '[0-9a-z-]+ [0-9a-f]{64}' build/oracle.log > build/oracle.out
    if [ "$status" -ne 0 ] || rg -q 'SCRIPT ERROR' build/oracle.log; then
        rg -v '^(Initialize godot-rust|Godot Engine|[0-9a-z-]+ [0-9a-f]{64}$)' build/oracle.log >&2
        diff tools/oracle.expected build/oracle.out
        exit 1
    fi
    diff tools/oracle.expected build/oracle.out || exit 1
    echo "oracle ok: $(tail -n 1 build/oracle.out)"
    just oracle-text

# Hash the game's text (spells, 도감, glossary, tile and creature hovers) in every language of Lang.NAMES and compare with tools/text_oracle.expected; names the groups that differ, exits 1.
oracle-text: rust import
    #!/usr/bin/env bash
    set -uo pipefail
    mkdir -p build
    {{ godot }} --headless --path . -s tools/text_oracle.gd > build/text_oracle.log 2>&1
    status=$?
    rg -x '[0-9a-z.]+ [0-9a-f]{64}' build/text_oracle.log > build/text_oracle.out
    if [ "$status" -ne 0 ] || rg -q 'SCRIPT ERROR' build/text_oracle.log; then
        rg -v '^(Initialize godot-rust|Godot Engine|[0-9a-z.]+ [0-9a-f]{64}$)' build/text_oracle.log >&2
        exit 1
    fi
    if ! diff -q tools/text_oracle.expected build/text_oracle.out >/dev/null; then
        echo "text oracle differs in:" >&2
        diff tools/text_oracle.expected build/text_oracle.out | rg '^[<>] ' | cut -d' ' -f2 | sort -u | rg -vx all >&2
        exit 1
    fi
    echo "text oracle ok: $(tail -n 1 build/text_oracle.out)"

# Play the bot again, write tools/oracle/*.cfg, tools/oracle.expected and tools/text_oracle.expected, and print what the runs cover; only for a change of rules on purpose.
oracle-record: rust import
    #!/usr/bin/env bash
    set -euo pipefail
    for script in oracle text_oracle; do
        log=$({{ godot }} --headless --path . -s "tools/$script.gd" -- --record 2>&1) || status=$?
        rg -v '^(Initialize godot-rust|Godot Engine)' <<<"$log" || true
        if [ "${status:-0}" -ne 0 ] || rg -q 'SCRIPT ERROR' <<<"$log"; then
            echo "error: tools/$script.gd --record failed" >&2
            exit 1
        fi
    done

# Print the oracle hash of one save file that is not in the set; exits 1 for a save of another version.
oracle-save path: rust import
    #!/usr/bin/env bash
    set -uo pipefail
    {{ godot }} --headless --path . -s tools/oracle.gd -- --save={{ path }} | rg -v '^(Initialize godot-rust|Godot Engine)'

# Time one read and one clone of 40 creatures in each storage shape of docs/plan-ecs.md.
bench-storage: rust import
    {{ godot }} --headless --path . -s tools/bench_storage.gd

# Replay a save (minus its last `back` actions) and explore from there; exits 1 on a back-and-forth loop.
explore-check save="~/.local/share/godot/app_userdata/미호/save.cfg" rounds="400" back="0": rust
    {{ godot }} --headless --path . --import
    {{ godot }} --headless --path . -s tools/explore_check.gd -- {{ save }} {{ rounds }} {{ back }}

# Print every Korean string literal under src/ with no entry in one of the assets/i18n tables (English, Japanese); exits 1 if any.
i18n-check: rust
    #!/usr/bin/env bash
    set -uo pipefail
    {{ godot }} --headless --path . --import >/dev/null 2>&1
    out=$({{ godot }} --headless --path . -s tools/i18n_check.gd 2>&1); status=$?
    rg -v '^(Initialize godot-rust|Godot Engine)' <<<"$out" || true
    exit "$status"

# Print, per storey, how many of N builds place a creature of a kind: just placed mulgwisin 50
placed kind seeds="50": rust
    {{ godot }} --headless --path . -s tools/placed.gd -- {{ kind }} {{ seeds }} | rg '^storey'

# Print how often each event room appears and can be opened over N seeds x 9 storeys.
event-rooms seeds="200": rust
    {{ godot }} --headless --path . --import
    {{ godot }} --headless --path . -s tools/event_rooms.gd -- {{ seeds }}

# Print each storey's faults, event and set room rates and build time over N seeds, on one skeleton if named.
maps seeds="100" skeleton="": rust
    {{ godot }} --headless --path . --import
    {{ godot }} --headless --path . -s tools/maps.gd -- {{ seeds }} {{ skeleton }}

# Print Miho's power against each depth's creatures as Markdown; measures on N processes (about 40 min on 7).
power procs="7": rust
    #!/usr/bin/env bash
    set -euo pipefail
    {{ godot }} --headless --path . --import >/dev/null 2>&1
    dir=$(mktemp -d -p "${XDG_CACHE_HOME:-$HOME/.cache}")
    trap 'gio trash "$dir"' EXIT
    pids=()
    for i in $(seq 0 $(({{ procs }} - 1))); do
        {{ godot }} --headless --path . -s tools/power.gd -- --shard=$i/{{ procs }} --memo="$dir" >/dev/null 2>&1 &
        pids+=($!)
    done
    for pid in "${pids[@]}"; do wait "$pid"; done
    {{ godot }} --headless --path . -s tools/power.gd -- --memo="$dir" 2>/dev/null | rg -v '^(Initialize godot-rust|Godot Engine)'

# Print how a plain bot fares from storey 1 over N seeds as Markdown: deaths, killers, one-blow deaths; on N processes.
survive seeds="200" procs="7": rust
    #!/usr/bin/env bash
    set -euo pipefail
    {{ godot }} --headless --path . --import >/dev/null 2>&1
    dir=$(mktemp -d -p "${XDG_CACHE_HOME:-$HOME/.cache}")
    trap 'gio trash "$dir"' EXIT
    pids=()
    for i in $(seq 0 $(({{ procs }} - 1))); do
        {{ godot }} --headless --path . -s tools/survive.gd -- --seeds={{ seeds }} --shard=$i/{{ procs }} --out="$dir" >/dev/null 2>&1 &
        pids+=($!)
    done
    for pid in "${pids[@]}"; do wait "$pid"; done
    {{ godot }} --headless --path . -s tools/survive.gd -- --merge="$dir" 2>/dev/null | rg -v '^(Initialize godot-rust|Godot Engine)'
