#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
vbin=${V_BIN:-$(command -v v)}
sokol=$(dirname "$vbin")/thirdparty/sokol
test_dir=$(mktemp -d "${TMPDIR:-/tmp}/vox-sokol-capture.XXXXXX")
trap 'rm -rf "$test_dir"' EXIT
modules=$(VOX_BUILD_TOOLS_CACHE_ROOT="$test_dir" sh tools/run_v_tool.sh prepare_ui2 "$vbin")
staged=$(dirname "$(readlink "$modules/sokol/c/declaration.c.v")")
test -f "$staged/sokol_app.h"
clang -fobjc-arc -Wno-deprecated-declarations -I"$staged" -I"$sokol" \
    -framework Cocoa -framework QuartzCore -framework Metal -framework MetalKit \
    tools/native_sokol_capture_test.m -o "$test_dir/test"
"$test_dir/test" > "$test_dir/log"
grep '^PASS hidden document host' "$test_dir/log"
