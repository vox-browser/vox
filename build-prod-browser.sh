#!/bin/sh
set -eu

# Build the optimized V-native browser for the current desktop platform.
#
# usage: build-prod-browser.sh [--no-parallel-cc | --parallel-cc] [--prod]
#
# v.mod selects the V backend. With the C backend, V splits C into units,
# compiles them concurrently
# (-parallel-cc) and links them with ThinLTO, which keeps cross-unit inlining.
# --no-parallel-cc compiles one sealed C unit instead: several times slower to
# build, for maximum binary performance and comparisons with single-unit builds.
# --prod selects V's literal -prod mode without custom C tuning. It defaults
# to one C unit; --parallel-cc selects V's literal -prod -parallel-cc defaults.
#
# Environment overrides:
#   V_BIN                     V compiler executable
#   UI2_SOURCE_DIR            V UI checkout (defaults to ~/.vmodules/ui)
#   LADYBIRD_V_GC            default: prealloc on macOS, boehm on Linux
#                            accepts boehm, boehm_full, prealloc, or none
#   LADYBIRD_V_PROFILE       V profiling report path (unset for normal builds)
#   LADYBIRD_V_PROFILE_FNS   comma-separated C function names to profile
#   VOX_BUILD_SCRATCH_DIR     compiler output root (defaults to Build/v)
#   VOX_BUILD_INPUT_COMPRESSOR  absolute path to afsctool for compact receipts and staging
#   VOX_BUILD_C_MODE          parallel (default) or single; set by the build supervisor
#   VOX_V8=1                  experimental: compile with -d vox_v8, which implements the
#                             JavaScriptCore C API on V8 (see docs/V8_ENGINE.md)
#   VOX_V8_ROOT               V8 headers/library prefix (default: Homebrew node's libnode)

single_c_unit_flag=
v_prod=${VOX_BUILD_V_PROD:-0}
v_prod_flag=
seen_single_option=0
parallel_c_unit_flag=
for argument in "$@"; do
    case "$argument" in
    --no-parallel-cc)
        if [ "$seen_single_option" = 1 ]; then
            echo "usage: build-prod-browser.sh [--no-parallel-cc | --parallel-cc] [--prod]" >&2; exit 2
        fi
        seen_single_option=1; single_c_unit_flag=--no-parallel-cc ;;
    --parallel-cc)
        if [ "$seen_single_option" = 1 ]; then
            echo "usage: build-prod-browser.sh [--no-parallel-cc | --parallel-cc] [--prod]" >&2; exit 2
        fi
        seen_single_option=1; parallel_c_unit_flag=--parallel-cc ;;
    --prod)
        if [ -n "$v_prod_flag" ]; then
            echo "usage: build-prod-browser.sh [--no-parallel-cc | --parallel-cc] [--prod]" >&2; exit 2
        fi
        v_prod=1; v_prod_flag=--prod ;;
    *)
        echo "usage: build-prod-browser.sh [--no-parallel-cc | --parallel-cc] [--prod]" >&2
        exit 2
        ;;
    esac
done
if [ -n "$v_prod_flag" ] && [ "$seen_single_option" = 0 ]; then single_c_unit_flag=--no-parallel-cc; fi
repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)
if [ "${VOX_BUILD_SUPERVISED:-0}" != 1 ]; then
    exec sh "$repo_dir/tools/run_v_tool.sh" rebuild_browser --build $single_c_unit_flag $parallel_c_unit_flag $v_prod_flag
fi

case "$(uname -s)" in
    Linux) exec sh "$(dirname -- "$0")/build-linux-browser.sh" "$@" ;;
    Darwin) ;;
    *) echo "Vox supports macOS and Linux" >&2; exit 1 ;;
esac
# Target the app's declared minimum macOS; otherwise clang stamps the host OS
# as the minimum version. Export it before any native helper is compiled: the
# AVIF helper is built ahead of the browser, and a
# build worker that is already running does not see the deploy environment.
MACOSX_DEPLOYMENT_TARGET=$(plutil -extract LSMinimumSystemVersion raw -o - "$repo_dir/packaging/Info.plist")
export MACOSX_DEPLOYMENT_TARGET

# A worker already running when the build protocol changes must finish its
# current job, then hand off before starting another compiler. The successor
# uses the same queued request and guard; no process is interrupted.
if [ "${VOX_BUILD_COMPILE_PROTOCOL:-}" != bundle-lease-v11-linear-inventory ]; then
    sh "$repo_dir/tools/run_v_tool.sh" rebuild_browser --upgrade-worker
    exit 75
fi
: "${VOX_BUILD_RECEIPT_DIR:?production build receipt directory is required}"
# Build one V dispatcher for this job and invoke each helper in a fresh process.
tool_dir=$(mktemp -d "${TMPDIR:-/tmp}/vox-production-tools.XXXXXX")
compile_dir=
cleanup_build() {
    if [ -n "$compile_dir" ]; then rm -rf "$compile_dir"; fi
    rm -rf "$tool_dir"
}
trap cleanup_build EXIT
sh "$repo_dir/tools/run_v_tool.sh" --compile-dispatcher "$tool_dir/build_tools"
v_tool() (
    # Only the manifest helper sets these variables for the compiler it runs.
    unset V_MACOS_V3_SOURCE_MANIFEST V_MACOS_V3_C_ERROR_DIR
    VFLAGS= V_MACOS_V3_NO_FALLBACK=1 "$tool_dir/build_tools" "$@"
)
v_tool production_source_manifest begin --root "$repo_dir" \
    --inventory "$VOX_BUILD_RECEIPT_DIR/source-inventory.json"

c_mode=${VOX_BUILD_C_MODE:-parallel}
if [ -n "$single_c_unit_flag" ]; then
    c_mode=single
fi
if [ -n "$parallel_c_unit_flag" ]; then c_mode=parallel; fi
case "$c_mode" in
    parallel|single) ;;
    *)
        echo "VOX_BUILD_C_MODE must be parallel or single" >&2
        exit 2
        ;;
esac

build_dir=${VOX_BUILD_OUTPUT_DIR:-"$repo_dir/Build/v"}
cache_dir="$repo_dir/Build/v"
bundle_dir="$build_dir/Vox.app"
binary_dir="$bundle_dir/Contents/MacOS"
resources_dir="$bundle_dir/Contents/Resources"

v_compiler=${V_BIN:-}
if [ -z "$v_compiler" ]; then
    if command -v v >/dev/null 2>&1; then
        v_compiler=$(command -v v)
    else
        v_compiler="$HOME/code/v/v"
    fi
fi

if [ ! -x "$v_compiler" ]; then
    echo "V compiler not found. Set V_BIN to an executable V compiler." >&2
    exit 1
fi
project_v_backend=$(v_tool browser_backend "$repo_dir")
v_backend=${VOX_BUILD_BACKEND:-$project_v_backend}
case "$v_backend" in c|fastc) ;; *) echo "Unsupported browser backend: $v_backend" >&2; exit 2 ;; esac
if [ "$v_backend" = c ] && [ "$c_mode" = parallel ] && [ -z "${LADYBIRD_V_PROFILE:-}" ]; then
    v_compiler=$(v_tool prepare_parallel_v "$v_compiler")
fi

# The browser owns temporary and retained allocations through scoped arenas.
# Keep the default on that ownership path; collector modes are explicit
# diagnostic overrides.
gc_mode=${LADYBIRD_V_GC:-prealloc}
case "$gc_mode" in
    boehm|boehm_full|prealloc|none) ;;
    *)
        echo "LADYBIRD_V_GC must be boehm, boehm_full, prealloc, or none" >&2
        exit 2
        ;;
esac

case "$(uname -m)" in
    arm64|aarch64|x86_64|amd64) ;;
    *)
        echo "Unsupported macOS architecture: $(uname -m)" >&2
        exit 1
        ;;
esac

mkdir -p "$binary_dir" "$resources_dir"
# Failed compiler jobs can leave Mach-O/object scratch directories beside their
# output. Keep those outside the app so they cannot invalidate bundle signing.
compiler_output_root=${VOX_BUILD_SCRATCH_DIR:-$build_dir}
input_compressor=${VOX_BUILD_INPUT_COMPRESSOR:-}
if [ -n "$input_compressor" ]; then
    case "$input_compressor" in
        /*) ;;
        *) echo 'VOX_BUILD_INPUT_COMPRESSOR needs an absolute path' >&2; exit 1 ;;
    esac
    if [ ! -f "$input_compressor" ] || [ ! -x "$input_compressor" ]; then
        echo "Compiler input compressor is not executable: $input_compressor" >&2; exit 1
    fi
    compiler_output_root=${VOX_BUILD_SCRATCH_DIR:-${TMPDIR:-/tmp}}
fi
mkdir -p "$compiler_output_root"
compile_dir=$(mktemp -d "$compiler_output_root/compiler-output.XXXXXX")
echo "Compiler outputs: $compile_dir"
cp "$repo_dir/packaging/Info.plist" "$bundle_dir/Contents/Info.plist"
cp "$repo_dir/packaging/Vox.icns" "$resources_dir/Vox.icns"
# Both executables use this resource set. Clone unchanged blocks on macOS
# volumes that support it so staging does not allocate a second snapshot.
for adblock_asset in engine.snapshot.bin engine.snapshot.json.gz engine.js.gz; do
    adblock_resource="adblock.$adblock_asset"
    if [ "$adblock_asset" = engine.snapshot.bin ]; then
        adblock_resource=adblock.snapshot.bin
    fi
    if ! cmp -s "$repo_dir/adblock/$adblock_asset" "$resources_dir/$adblock_resource"; then
        adblock_resource_dir=$(mktemp -d "$resources_dir/.adblock-resource.XXXXXX")
        adblock_resource_tmp="$adblock_resource_dir/$adblock_resource"
        cp -c "$repo_dir/adblock/$adblock_asset" "$adblock_resource_tmp"
        chmod 644 "$adblock_resource_tmp"
        mv -f "$adblock_resource_tmp" "$resources_dir/$adblock_resource"
        rmdir "$adblock_resource_dir"
    fi
done

mkdir -p "$resources_dir/intl"
cp -c "$repo_dir/libjs/intl_data/locales.dat" "$resources_dir/intl/locales.dat"
cp -c "$repo_dir/libjs/intl_collation_data/root.dat" "$resources_dir/intl/collation-root.dat"

extra_cflags=""
if [ "$gc_mode" = boehm ] || [ "$gc_mode" = boehm_full ]; then
    # The compatibility compiler's source-built collector has only 2048
    # static-root ranges. AppKit/Metal's dyld images exceed that limit; match
    # the large configuration used by current V and its macOS GC archives.
    extra_cflags="-DLARGE_CONFIG=1"
fi
# Mach-O keeps referenced entry points and initializers. Drop unreachable native
# backends and their unreferenced dylibs from the production executable.
# Helper libraries (AVIF, JPEG XL, the optional V8 bridge) are installed
# beside the executable and resolve through @executable_path.
extra_ldflags="-Wl,-dead_strip,-dead_strip_dylibs -Wl,-rpath,@executable_path"
# Native dependencies come from Homebrew (see README.md). AVIF and FFmpeg are
# optional: without them the bundle omits AVIF decoding and video playback.
avif_library=""
if avif_root=$(v_tool macos_dependency_prefix libavif 2>/dev/null); then
    avif_library="$build_dir/libVoxAVIF.dylib"
    v_tool build_native_avif --sdk-root "$avif_root" --output "$avif_library"
fi
# AppKit's -[NSApplication init] blocks on a TCC launch-disclosure check that
# took 45-60 ms for this bundle identifier, and the run loop's first App Nap
# policy update on 6-13 ms of RunningBoard XPC. native/launch_interpose_darwin.c
# makes those calls on background queues. dyld applies interposing only from
# libraries loaded at launch, so the executable links this one as needed. The
# load is weak: the build runs the executable before the bundle holds the
# library, and without it the calls stay synchronous.
launch_library="$build_dir/libVoxLaunch.dylib"
clang -std=c11 -O2 -fPIC -fvisibility=hidden -Wall -Wextra -dynamiclib \
    "$repo_dir/native/launch_interpose_darwin.c" \
    -Wl,-U,_TCCAccessLaunchDisclosurePromptIfNeeded -Wl,-U,_rbs_acquire_appnap_assertion \
    -Wl,-install_name,@rpath/libVoxLaunch.dylib -o "$launch_library"
extra_ldflags="$extra_ldflags -L$build_dir -Wl,-needed-lVoxLaunch -Wl,-weak-lVoxLaunch"
# Opaque document snapshots compress through libVoxSnapshotDeflate.dylib
# (native/snapshot_deflate_darwin.cpp with the pinned static libdeflate). The
# capture encoder loads it beside the executable on its first snapshot; without
# it, snapshots use the parallel zlib bands, which cost about six times the
# instructions on a typical page capture.
snapshot_deflate_library=""
if snapshot_deflate_root=$(python3 "$repo_dir/tools/build_snapshot_deflate.py"); then
    snapshot_deflate_library="$build_dir/libVoxSnapshotDeflate.dylib"
    clang++ -std=c++20 -O3 -fno-rtti -fno-exceptions -fPIC -dynamiclib -fvisibility=hidden \
        -I"$snapshot_deflate_root/libdeflate-1.24" "$repo_dir/native/snapshot_deflate_darwin.cpp" \
        "$snapshot_deflate_root/snapshot-build/libdeflate.a" "-Wl,-unexported_symbol,_libdeflate_*" \
        -Wl,-install_name,@rpath/libVoxSnapshotDeflate.dylib -o "$snapshot_deflate_library"
fi
# FFmpeg's libraries load on first use (native/include/native_ffmpeg_darwin.h),
# at the major versions of these headers; only the headers are needed here.
if ffmpeg_root=$(v_tool macos_dependency_prefix ffmpeg 2>/dev/null); then
    extra_cflags="$extra_cflags -DLADYBIRD_V_HAS_FFMPEG -I\"$ffmpeg_root/include\""
fi

# `-d vox_v8` (VOX_V8=1) is an experimental compile-time backend: the
# JavaScriptCore C API that every binding uses, implemented on V8
# (browserjs/v8/jsc_on_v8.cpp). Its V8 headers need C++20, which V's helper
# objects do not use, so build it as a library here. Homebrew's node exports
# V8's API from libnode; VOX_V8_ROOT selects another prefix.
v8_library=
if [ "${VOX_V8:-0}" = 1 ]; then
    v8_root=${VOX_V8_ROOT:-/opt/homebrew}
    v8_runtime=
    for candidate in "$v8_root"/lib/libnode.*.dylib; do
        if [ -f "$candidate" ]; then v8_runtime=$candidate; fi
    done
    if [ -z "$v8_runtime" ] || [ ! -f "$v8_root/include/node/v8.h" ]; then
        echo "VOX_V8=1 needs V8 headers and libnode under $v8_root (brew install node)" >&2
        exit 2
    fi
    v8_library="$build_dir/libVoxJSCOnV8.dylib"
    clang++ -std=c++20 -O3 -fPIC -dynamiclib -fvisibility=hidden \
        -I"$v8_root/include/node" -I"$repo_dir/browserjs/v8/include" \
        "$repo_dir/browserjs/v8/jsc_on_v8.cpp" "$v8_runtime" \
        -framework CoreFoundation -Wl,-rpath,"$v8_root/lib" \
        -Wl,-install_name,@rpath/libVoxJSCOnV8.dylib -o "$v8_library"
    extra_ldflags="$extra_ldflags -L$build_dir -lVoxJSCOnV8"
fi

# This V checkout currently selects both the C and native `time.zoneinfo`
# backends for this large single-file build. Excluding the native backend keeps
# the normal macOS C implementation and avoids duplicate method definitions.
zoneinfo_exclude='@vlib/time/zoneinfo.native.v'

# Build with the current V compiler. Its driver otherwise retries a failed
# build with the 0.5.2 compatibility compiler, which would silently produce a
# browser from a different frontend; fail instead.
V_MACOS_V3_NO_FALLBACK=1
export V_MACOS_V3_NO_FALLBACK
# The compatibility compiler's -prod mode snapshotted every pointer in live
# aggregates around calls, turning CSS token parsing quadratic. Optimize the
# generated C directly instead. Pointer-aware Boehm traces the live object
# graph while leaving pointer-free buffers atomic. Optimized forced-GC tests
# cover nested token strings, CSSOM values and arena records. boehm_full
# remains available as an ownership diagnostic.
ui2_modules=$(v_tool prepare_ui2 "$v_compiler")
http_modules=$(v_tool prepare_http_compat "$v_compiler")
# Fetch the optimized VPM archive without Homebrew's optional Graphite2 VM.
harfbuzz_root=$(v_tool build_harfbuzz)
cp "$harfbuzz_root/LICENSE.harfbuzz" "$resources_dir/harfbuzz-LICENSE.txt"
prealloc_modules=""
# Every collector uses glyph-index lookup in the platform font bridge. Avoid
# decoding x.ttf's dense Unicode vectors only to discard them after each face
# initialization. Stage the same checked initializer for every browser build.
font_modules=$(v_tool prepare_font_runtime "$v_compiler")
if [ "$gc_mode" = prealloc ]; then
    prealloc_modules=$(v_tool prepare_prealloc_runtime "$v_compiler" "$cache_dir/prealloc-runtime")
    v_compiler="$prealloc_modules/compiler/v"
fi
# Anchor package names at the repository; see build-linux-browser.sh. Without
# it, a checkout under `modules`, `.vmodules`, `vlib` or another v.mod compiles
# `encoding` as `vox2.encoding` while imports still resolve to vlib's name.
if [ -n "$input_compressor" ] && { [ "$v_backend" != c ] || [ "$c_mode" != single ]; }; then
    echo 'Compact compiler inputs require the single-unit C build' >&2
    exit 1
fi
set -- -cc clang -memory-limit 10G -exclude "$zoneinfo_exclude" -enable-globals -d vox_sparse_ttf \
    -d vox_production -d vox_ui2 -d vox_packaged_adblock_assets -d vox_packaged_intl_data \
    -path "$repo_dir|$prealloc_modules|$font_modules|$http_modules|$ui2_modules|@vmodules|@vlib"
if [ "${VOX_KEEP_C:-0}" = 1 ]; then
    set -- "$@" -keepc
fi
if [ -n "$v8_library" ]; then
    set -- "$@" -d vox_v8
fi
if [ "${VOX_DOCUMENT_RETENTION_DIAGNOSTICS:-0}" = 1 ]; then
    set -- "$@" -d vox_document_retention_diagnostics
fi
if [ "${VOX_PHASE_DIAGNOSTICS:-0}" = 1 ]; then
    set -- "$@" -d vox_phase_diagnostics
fi
if [ "${VOX_CSS_DIAGNOSTICS:-0}" = 1 ]; then
    set -- "$@" -d vox_css_diagnostics
fi
if [ "$gc_mode" = prealloc ] && [ "${VOX_PREALLOC_SAMPLER:-0}" = 1 ]; then
    # Diagnostic build: sample the sites of never-reclaimed allocations
    # (tools/prealloc_allocation_sampler.c). Needs the allocator hook in V's
    # prealloc arena.
    set -- "$@" -d prealloc_alloc_hook
    mkdir -p "$repo_dir/Build/v"
    sampler_object="$repo_dir/Build/v/prealloc_allocation_sampler.o"
    cc -O2 -c "$repo_dir/tools/prealloc_allocation_sampler.c" -o "$sampler_object"
    extra_ldflags="$extra_ldflags $sampler_object"
fi
if [ "$gc_mode" = prealloc ] && [ "${VOX_BUILD_JS_HEAP:-1}" = 1 ]; then
    # Collect what JavaScript allocates and no longer reaches (platform/js_heap.c);
    # arena memory stays uncollected and serves as the collector's roots.
    # VOX_BUILD_JS_HEAP=0 builds without it; VOX_JS_HEAP=0 turns it off at run time.
    set -- "$@" -d vox_js_heap
fi
if [ "$gc_mode" = prealloc ]; then
    # Thread-local bump arenas without a collector; V's free() is a no-op.
    # -prealloc leaves V's default collector selected, so deselect it too.
    # Avoid retaining the imported-module cache graph and declaration-notice
    # analysis alongside the complete prealloc browser under the 10 GiB budget.
    set -- "$@" -w -n -nocache -prealloc -gc none
    # Optimize the generated engine translation unit without changing V's
    # runtime checks or floating-point semantics. Matched CNN controls retain
    # the same native inputs; -O3 removes additional layout/cascade overhead.
    # The generated translation unit contains many small style/layout adapters.
    # Inline across those adapters without relaxing checks or FP semantics.
    if [ "$v_prod" != 1 ]; then
        extra_cflags="$extra_cflags -O3 -mllvm -inline-threshold=1500"
        # ThinLTO inlines across split C units at link time; keep the same threshold.
        parallel_lto_ldflags=" -Wl,-mllvm,-inline-threshold=1500"
    fi
elif [ "$gc_mode" != none ]; then
    set -- "$@" -gc "$gc_mode"
    if [ "$(uname -m)" = arm64 ] && [ "$(getconf PAGESIZE)" = 16384 ]; then
        # Apple Silicon can return only whole 16 KiB pages to the OS. A
        # prebuilt collector's 4 KiB blocks strand free space beside live
        # blocks in the same page. Use V's source-built collector with one
        # allocation block per native page; keep its normal ownership rules.
        set -- "$@" -d use_bundled_libgc
        extra_cflags="$extra_cflags -DHBLKSIZE=16384"
    fi
    extra_cflags="$extra_cflags -O2"
else
    set -- "$@" -prod -gc none
fi
if [ "$v_prod" = 1 ]; then set -- "$@" -prod; fi
requested_c_mode=$c_mode
if [ -n "${LADYBIRD_V_PROFILE:-}" ]; then
    # V compiles profiled programs as one unit inside the resident compiler.
    c_mode=single
    set -- "$@" -profile "$LADYBIRD_V_PROFILE" -profile-no-inline \
        -profile-fns "${LADYBIRD_V_PROFILE_FNS:-main__BrowserApp_install_loaded_page,layout__run_document_layout_with_renderer_mode}"
    # V emits profiling stdio calls ahead of the macOS stdio declarations.
    # Include those declarations first, without fortified function-like macros
    # that would rewrite the compatibility compiler's own C prototypes.
    extra_cflags="$extra_cflags -D_FORTIFY_SOURCE=0 -include stdio.h"
fi
# Finish all source-consuming helper work before sealing browser C inputs.
(
if [ "$gc_mode" = prealloc ]; then
    cd "$prealloc_modules/compiler"
fi
# Keep the filter worker's entry point independent of browser/UI initialization.
# It uses the same engine, snapshot resource and private transport as self-exec.
helper_tmp="$compile_dir/VoxAdblockWorker"
set -- -b "$v_backend" -cc clang -memory-limit 10G -exclude "$zoneinfo_exclude" -enable-globals -d vox_sparse_ttf -d vox_filter_worker_minimal_links \
    -d vox_packaged_adblock_assets \
    -path "$repo_dir|$prealloc_modules|$font_modules|$http_modules|@vmodules|@vlib"
helper_cflags=-O2
if [ "$gc_mode" = prealloc ]; then
    set -- "$@" -w -n -nocache -prealloc -gc none
    if [ "$v_prod" = 1 ]; then helper_cflags=; fi
elif [ "$gc_mode" != none ]; then
    set -- "$@" -gc "$gc_mode"
    helper_cflags="$helper_cflags -DLARGE_CONFIG=1"
    if [ "$(uname -m)" = arm64 ] && [ "$(getconf PAGESIZE)" = 16384 ]; then
        set -- "$@" -d use_bundled_libgc
        helper_cflags="$helper_cflags -DHBLKSIZE=16384"
    fi
else
    set -- "$@" -prod -gc none
fi
if [ "$v_prod" = 1 ]; then set -- "$@" -prod; fi
# Imported font/runtime modules may contribute link flags without any live
# helper symbols. Do not initialize their unused native libraries at startup.
export V_MACOS_V3_SOURCE_MANIFEST=1
export V_MACOS_V3_C_ERROR_DIR="$VOX_BUILD_RECEIPT_DIR/worker-sources"
# Compile the module directory so FastC enables full language support, including
# the generic JSON transport. Its single-file mode uses a restricted parser.
v_tool production_source_manifest compile --root "$repo_dir" \
    --inventory "$VOX_BUILD_RECEIPT_DIR/source-inventory.json" \
    --component-dir "$VOX_BUILD_RECEIPT_DIR/worker-sources" \
    --command "$v_compiler" "$@" -cflags "$helper_cflags" -ldflags "-Wl,-dead_strip,-dead_strip_dylibs" \
    -o "$helper_tmp" "$repo_dir/tools/adblock-worker-mini"
# Keep the parsed-source proof and release the temporary worker translation.
rm -f "${helper_tmp}.c"
chmod 755 "$helper_tmp"
if command -v codesign >/dev/null 2>&1; then
    codesign --force --sign - --entitlements "$repo_dir/packaging/Vox.entitlements.plist" "$helper_tmp" >/dev/null
fi
mv -f "$helper_tmp" "$binary_dir/VoxAdblockWorker"

)

echo "Building Vox ($c_mode C) with: $* -cflags $extra_cflags"
# Root browser features are split across main.v and companion module files.
if [ "$gc_mode" = prealloc ]; then
    # V resolves builtin from its compiler root rather than -path. The staged
    # executable/library view selects our bounded allocator without editing V.
    cd "$prealloc_modules/compiler"
else
    cd "$repo_dir"
fi
if [ "$v_backend" = fastc ]; then
    # FastC compiles its own C units and does not support -dump-c-flags or
    # parsed-buffer manifests. The supervisor retains its whole-input identity
    # check before publication; there is no fallback to the C frontend.
    v_prod_json=false
    if [ "$v_prod" = 1 ]; then v_prod_json=true; fi
    printf '{"backend": "fastc", "mode": "fastc", "requested": "%s", "v_prod": %s}\n' \
        "$requested_c_mode" "$v_prod_json" > "$VOX_BUILD_RECEIPT_DIR/c-compile.json"
    v_tool production_source_manifest compile --root "$repo_dir" \
        --inventory "$VOX_BUILD_RECEIPT_DIR/source-inventory.json" \
        --component-dir "$VOX_BUILD_RECEIPT_DIR/browser-sources" --command "$v_compiler" -b fastc "$@" \
        -cflags "$extra_cflags" -ldflags "$extra_ldflags" -o "$compile_dir/Vox" "$repo_dir"
elif [ "$c_mode" = parallel ]; then
    (
        # V compiles and links the split units. If it cannot split the native
        # headers, the helper leaves no executable and the fallback runs.
        # Explicit -b c also retains a second copy of the generated C. Rely on
        # the project backend when it already selects C. VOX_KEEP_C still works.
        if [ "$project_v_backend" != c ]; then set -- -b c "$@"; fi
        if [ "$v_prod" = 1 ]; then
            v_tool parallel_browser_compile --receipt "$VOX_BUILD_RECEIPT_DIR" \
                --output "$compile_dir/Vox" -- "$v_compiler" "$@" \
                -cflags "$extra_cflags" -ldflags "$extra_ldflags" "$repo_dir"
        else
            v_tool parallel_browser_compile --receipt "$VOX_BUILD_RECEIPT_DIR" \
                --output "$compile_dir/Vox" -- "$v_compiler" "$@" \
                -cflags "$extra_cflags -flto=thin" \
                -ldflags "$extra_ldflags -flto=thin${parallel_lto_ldflags:-}" "$repo_dir"
        fi
    )
else
    v_prod_json=false
    if [ "$v_prod" = 1 ]; then v_prod_json=true; fi
    printf '{"mode": "single", "requested": "%s", "v_prod": %s}\n' "$requested_c_mode" "$v_prod_json" > "$VOX_BUILD_RECEIPT_DIR/c-compile.json"
fi
if [ ! -f "$compile_dir/Vox" ]; then
    generated_dir="$VOX_BUILD_RECEIPT_DIR/generated"
    mkdir -p "$generated_dir"
    generated_source="$generated_dir/Vox.c"
    if [ -n "$input_compressor" ]; then
        input_scratch="$compile_dir/frozen-input-work"
        mkdir "$input_scratch"
        generated_source="$input_scratch/Vox.c"
    fi
    export V_MACOS_V3_SOURCE_MANIFEST=1
    export V_MACOS_V3_C_ERROR_DIR="$VOX_BUILD_RECEIPT_DIR/browser-sources"
    compile_browser_v() {
        v_tool production_source_manifest compile --root "$repo_dir" \
            --inventory "$VOX_BUILD_RECEIPT_DIR/source-inventory.json" \
            --component-dir "$VOX_BUILD_RECEIPT_DIR/browser-sources" --command "$v_compiler" -b c "$@"
    }
    if [ -n "$extra_ldflags" ]; then
        compile_browser_v "$@" \
            -cflags "$extra_cflags" -ldflags "$extra_ldflags" \
            -dump-c-flags "$generated_dir/Vox.flags" -o "$generated_source" "$repo_dir"
    else
        compile_browser_v "$@" \
            -cflags "$extra_cflags" \
            -dump-c-flags "$generated_dir/Vox.flags" -o "$generated_source" "$repo_dir"
    fi
    set -- --root "$repo_dir" --stage "$build_dir" --receipt "$VOX_BUILD_RECEIPT_DIR" \
        --source "$generated_dir/Vox.c" --flags "$generated_dir/Vox.flags" --output "$compile_dir/Vox"
    if [ -n "$input_compressor" ]; then
        set -- "$@" --input-scratch "$input_scratch" --input-compressor "$input_compressor"
    fi
    if [ -f "$VOX_BUILD_RECEIPT_DIR/worker-sources/v_sources" ] || \
       [ -f "$VOX_BUILD_RECEIPT_DIR/browser-sources/v_sources" ]; then
        # A compiler without manifest support retains the whole-tree check.
        # Partial manifests fail in combine rather than weakening verification.
        v_tool production_source_manifest combine --parsed --root "$repo_dir" \
            --inventory "$VOX_BUILD_RECEIPT_DIR/source-inventory.json" \
            --component "$VOX_BUILD_RECEIPT_DIR/worker-sources" \
            --component "$VOX_BUILD_RECEIPT_DIR/browser-sources" \
            --output "$VOX_BUILD_RECEIPT_DIR/source-manifest.json"
        set -- "$@" --source-manifest "$VOX_BUILD_RECEIPT_DIR/source-manifest.json" \
            --source-inventory "$VOX_BUILD_RECEIPT_DIR/source-inventory.json" \
            --parsed-component "$VOX_BUILD_RECEIPT_DIR/worker-sources" \
            --parsed-component "$VOX_BUILD_RECEIPT_DIR/browser-sources"
    fi
    v_tool freeze_browser_compile "$@"
fi
executable="$compile_dir/Vox"
# Build the common native runner once with the browser's generated Value ABI.
# Keep the object in signed resources so cold LibJS batches can link it directly.
if [ "$(uname -m)" = arm64 ] && [ -z "$v8_library" ]; then
    runner_source="$compile_dir/libjs-bulk-runner.c"
    runner_object=$("$executable" --vox-emit-native-bulk-runner "$runner_source")
    /usr/bin/clang -O2 -std=c11 -fno-strict-aliasing -c "$runner_source" \
        -o "$resources_dir/$runner_object"
    runner_library_name="${runner_object%.o}.dylib"
    runner_library="$compile_dir/$runner_library_name"
    /usr/bin/clang -dynamiclib "$resources_dir/$runner_object" \
        -Wl,-exported_symbol,_vox_arm64_bulk_dispatch \
        "-Wl,-install_name,@loader_path/$runner_library_name" -o "$runner_library"
    codesign --force --sign - "$runner_library" >/dev/null
    mv -f "$runner_library" "$binary_dir/$runner_library_name"
fi
rm -f "$binary_dir/libVoxLibJSBulkRunner.dylib"
# Perform Mach-O rewrites in compiler scratch, where install_name_tool can
# create its temporary executable even when the bundle volume is nearly full.
v_tool localize_bundle_rpaths "$executable" "$build_dir"
v_tool build_harfbuzz --check-executable "$executable"
sign_in_scratch=0
if [ -n "$input_compressor" ] || [ "$(stat -f %d "$compile_dir")" != "$(stat -f %d "$binary_dir")" ]; then
    sign_in_scratch=1
else
    mv -f "$executable" "$binary_dir/Vox"
fi

# JPEG XL is decoded by the V jpegxl module; drop the former Rust helper.
rm -f "$binary_dir/libVoxJPEGXL.dylib"

if [ -n "$avif_library" ]; then
    avif_resource_tmp=$(mktemp "$binary_dir/.avif.XXXXXX")
    cp "$avif_library" "$avif_resource_tmp"
    chmod 755 "$avif_resource_tmp"
    mv -f "$avif_resource_tmp" "$binary_dir/libVoxAVIF.dylib"
    if command -v codesign >/dev/null 2>&1; then
        codesign --force --sign - "$binary_dir/libVoxAVIF.dylib" >/dev/null
    fi
else
    rm -f "$binary_dir/libVoxAVIF.dylib"
fi

if [ -n "$snapshot_deflate_library" ]; then
    snapshot_deflate_tmp=$(mktemp "$binary_dir/.snapshot-deflate.XXXXXX")
    cp "$snapshot_deflate_library" "$snapshot_deflate_tmp"
    chmod 755 "$snapshot_deflate_tmp"
    mv -f "$snapshot_deflate_tmp" "$binary_dir/libVoxSnapshotDeflate.dylib"
    if command -v codesign >/dev/null 2>&1; then
        codesign --force --sign - "$binary_dir/libVoxSnapshotDeflate.dylib" >/dev/null
    fi
    cp "$snapshot_deflate_root/libdeflate-1.24/COPYING" "$resources_dir/libdeflate-LICENSE.txt"
else
    rm -f "$binary_dir/libVoxSnapshotDeflate.dylib" "$resources_dir/libdeflate-LICENSE.txt"
fi

launch_resource_tmp=$(mktemp "$binary_dir/.launch.XXXXXX")
cp "$launch_library" "$launch_resource_tmp"
chmod 755 "$launch_resource_tmp"
mv -f "$launch_resource_tmp" "$binary_dir/libVoxLaunch.dylib"
if command -v codesign >/dev/null 2>&1; then
    codesign --force --sign - "$binary_dir/libVoxLaunch.dylib" >/dev/null
fi

# Earlier bundles shipped Skia bridges; Vox no longer builds or loads them.
rm -f "$binary_dir/libLadybirdVSkiaText.dylib" "$binary_dir/libVoxGraphite.dylib" \
    "$binary_dir/libVoxGraphiteDawn.dylib"

if [ -n "$v8_library" ]; then
    v8_resource_tmp=$(mktemp "$binary_dir/.v8-backend.XXXXXX")
    cp "$v8_library" "$v8_resource_tmp"
    chmod 755 "$v8_resource_tmp"
    mv -f "$v8_resource_tmp" "$binary_dir/libVoxJSCOnV8.dylib"
    if command -v codesign >/dev/null 2>&1; then
        codesign --force --sign - "$binary_dir/libVoxJSCOnV8.dylib" >/dev/null
    fi
else
    rm -f "$binary_dir/libVoxJSCOnV8.dylib"
fi

# Current macOS JavaScriptCore requires this entitlement for its JIT,
# including when the embedding app is ad-hoc signed.
entitlements="$repo_dir/packaging/Vox.entitlements.plist"
if [ -n "$input_compressor" ]; then
    v_tool stage_compact_browser --input-compressor "$input_compressor" \
        --executable "$executable" --bundle "$bundle_dir" --entitlements "$entitlements"
elif [ "$sign_in_scratch" = 1 ]; then
    v_tool stage_compact_browser --executable "$executable" --bundle "$bundle_dir" \
        --entitlements "$entitlements"
elif command -v codesign >/dev/null 2>&1; then
    codesign --force --sign - --entitlements "$entitlements" "$bundle_dir" >/dev/null
fi
echo "Built production Vox app: $bundle_dir"
echo "Run: open '$bundle_dir'"
