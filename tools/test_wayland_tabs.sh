#!/bin/sh
# Give the Sokol probe a private compositor with no XWayland fallback.
set -eu
unset DISPLAY
XDG_RUNTIME_DIR=$(mktemp -d)
export XDG_RUNTIME_DIR WAYLAND_DISPLAY=vox-tabs LIBGL_ALWAYS_SOFTWARE=1
weston -B headless --renderer=pixman --shell=kiosk-shell.so --no-config -S "$WAYLAND_DISPLAY" &
pid=$!
cleanup() {
    kill "$pid" 2>/dev/null || true
    wait "$pid" || true
    rmdir "$XDG_RUNTIME_DIR"
}
trap cleanup EXIT
attempt=0
while [ ! -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]; do
    kill -0 "$pid"
    attempt=$((attempt + 1))
    [ "$attempt" -lt 100 ] || exit 1
    sleep .05
done
"$1"
