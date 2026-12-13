#!/bin/sh
# Bootstrap build tools using only the V compiler and the host shell.
set -eu
repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
tool=$1
shift
case "$tool" in
    --compile-dispatcher)
        if [ "$#" -ne 1 ]; then
            echo 'Usage: run_v_tool.sh --compile-dispatcher OUTPUT' >&2
            exit 2
        fi
        ;;
    *[!a-zA-Z0-9_]*) echo 'Invalid Vox tool name' >&2; exit 2 ;;
esac
v_tool_compiler=${V_BIN:-}
if [ -z "$v_tool_compiler" ]; then
    v_tool_compiler=$(command -v v || true)
    v_tool_compiler=${v_tool_compiler:-"$HOME/code/v/v"}
fi
V_MACOS_V3_NO_FALLBACK=1
VFLAGS=
export V_MACOS_V3_NO_FALLBACK VFLAGS
# A browser compiler's manifest destination must not receive the bootstrap
# tool's own parsed sources.
unset V_MACOS_V3_SOURCE_MANIFEST V_MACOS_V3_C_ERROR_DIR
compile_tool() (
    output=$1
    source=$2
    # Release the bootstrap C before a helper starts another compiler.
    trap 'rm -f "${output}.c"' EXIT
    "$v_tool_compiler" -skip-running -b c -memory-limit 10G -o "$output" "$repo_dir/tools/$source.vsh"
)
if [ "$tool" = --compile-dispatcher ]; then
    compile_tool "$1" build_tools
    exit
fi
# V frontends may retain their generated C beside the requested output.
# Keep bootstrap output ephemeral and away from the source checkout.
tool_output_dir=$(mktemp -d "${TMPDIR:-/tmp}/vox-build-tool.XXXXXX")
trap 'rm -rf "$tool_output_dir"' EXIT
tool_executable="$tool_output_dir/$tool"
compile_tool "$tool_executable" "$tool"
"$tool_executable" "$@"
