Vox-owned UI is declared in shared V UI components under the
[UI implementation rule](../../AGENTS.md#ui-implementation). The
[migration audit](../../docs/UI2_MIGRATION_AUDIT.md) maps the former Cocoa and GG
owners to their replacements and explains the retained native boundaries.

`browserapp/browser_chrome.v`, `browserapp/browser_tabs_ui.v`, `bookmarkui/`,
`browserapp/browser_settings.v`, and `browserui/` supply controls, layout, styling,
actions, accessibility labels, popup state and shortcut decisions. Enter submits
the address. Typing opens the address suggestions of `browserui/address_suggestions.v`,
ranked from history and bookmarks: text typed at the start of a visited host is
completed inline, Up/Down show rows in the field, Escape returns from a moved
selection to the typed text, and Enter or a click opens the selected row. The
adapter's `select_embedded_text_range` selects the completion in AppKit's field
editor or the custom renderer's editor. Cmd+L focuses/selects the address.
Cmd+Shift+D toggles diagnostics;
Cmd+Shift+B toggles bookmarks; Cmd+D saves the committed page. Windows/Linux use
Ctrl for those commands. Cmd+Option+I or F12 (Ctrl+Shift+I) toggles the docked
[developer tools](../../devtools/README.md), Cmd+Shift+C (Ctrl+Shift+C) picks
an element in the page and Cmd+Option+J (Ctrl+Shift+J) opens the console. Browser settings use Cmd+, on macOS and Ctrl+, elsewhere.
Native field editing, selection, clipboard and IME stay with V UI's backend.

Tabs retain the classic sloped shoulders, overlapping edges, thin outline and
active-tab seam into the toolbar. Inactive tabs are filled slightly lighter than
the strip with a softer outline, and the strip's edge continues under them. The
favicon, title and close cross share one centered band. Their contour, stacking,
palette and the vector close cross and new-tab plus are declared in
`browserui/tabs.v`. V UI's embedding
adapter supplies a generic `VectorPath` decoration for native and custom
renderers; it contains no tab-specific drawing code. Packed V UI colors use sRGB
on both backends.

The combined tab strip and toolbar is 60px normally and 92px with diagnostics.
The bookmarks bar adds 28px. The document viewport follows that height. V UI
reconciles keyed controls, preserving editing state across resize/status updates.
A V timer samples browser-plus-worker memory once a second and updates only the
V UI RAM label; it stops on unmount. It does not invalidate the document painter.

The vector, icon, native/custom embedding and input APIs live in
[upstream V UI](https://github.com/vlang/ui/blob/master/docs/embedding.md).
Vox uses the latest upstream V UI. Install it with `v install ui` and
update an existing installation with `v up ui`. To use a separate checkout:

```sh
git clone --depth 1 https://github.com/vlang/ui.git ../ui
export UI2_SOURCE_DIR="$(cd ../ui && pwd)"
# Refresh that checkout later:
git -C "$UI2_SOURCE_DIR" pull --ff-only
```

`tools/prepare_ui2.vsh` links the selected checkout into the compiler module path.
On macOS, `tools/buildtools/ui.v` stages a cached overlay for native header
ownership, manifest compatibility and the AppKit embedding backend. The overlay
leaves the selected checkout untouched. Re-run preparation after updating it.
Local builds
use `UI2_SOURCE_DIR`, or `~/.vmodules/ui` (`$VMODULES/ui`) by default. CI fetches
upstream HEAD for each run. The instruction benchmark uses that same fetched
checkout for both variants and records the actual revision in its evidence.

The script prints the module search path containing V UI and the separate V/GG
compiler compatibility modules. Keep it ahead of other shared module caches.
Preparation checks for the V UI module and embedding API files; the V compiler
checks the APIs used by Vox. Stable V UI IDs are exposed as native view identifiers for
accessibility/testing tools.

The macOS caption controls send `minimize` and `fullscreen` through
`ui.embedded_host_action`. The staged backend targets the mounted borderless
window. When the active tab changes, the group passes the windowed restore
frame and fullscreen destination to the selected process. Run
`tools/test_native_browser_tab_processes.py --fullscreen` with a fresh
`--output` directory under the memory guard to exercise the green button,
a new foreground tab, switching back and restoring the window.

Check dependency selection and the Linux module-search contract without compiling
the browser:

```sh
python3 tools/prepare_ui2_test.py
python3 tools/build_linux_browser_test.py
```

Linux uses the same element tree through V UI's custom renderer in the existing
GG pass. `embedded_elements_custom.c.v` handles event delivery and text editing;
`embedded_host_linux` forwards generic window operations to X11. There is no
separate browser-owned GG control implementation. The custom renderer does not
establish Linux graphics or window parity when tested on macOS.

Run expensive compilation through `tools/run_memory_bounded.vsh` with unique lock
and report paths, then execute focused binaries with `--limit-gib 3`. Supply
`-memory-limit 10G` to V. For example:

```sh
sh tools/run_v_tool.sh run_memory_bounded --lock Build/ui2-address-build.lock \
  --report Build/ui2-address-build.json -- \
  sh tools/test_address_bar.sh -memory-limit 10G -skip-running -o Build/ui2-address-test
sh tools/run_v_tool.sh run_memory_bounded --limit-gib 3 --lock Build/ui2-address-run.lock \
  --report Build/ui2-address-run.json -- env VOX_TEST_WINDOW=1 Build/ui2-address-test
```

The same runner accepts `VOX_CHROME_TEST_FILE` for
`browserapp/browser_tabs_test.v`, `browserapp/browser_tab_favicon_test.v`,
`browserapp/browser_tabs_portable_test.v`, `browserapp/browser_bookmarks_test.v`,
`browserapp/browser_settings_test.v`, `browserapp/link_context_menu_test.v`,
`browserapp/select_picker_test.v`, `memorymgmt/memory_status_test.v`,
`browserapp/browser_window_state_test.v`, and `browserapp/history_swipe_test.v`.
Sources are linked from the canonical checkout, including for the settings test.

Small component checks avoid compiling the document engine. Use the preparation
script's complete printed search path in `-path`:

```sh
ui2_modules=$(sh tools/run_v_tool.sh prepare_ui2)
v -enable-globals -memory-limit 10G -cc clang \
  -path "$ui2_modules|.|@vmodules|@vlib" test browserui
v -enable-globals -memory-limit 10G -cc clang -d vox_ui2 \
  -path "$ui2_modules|.|@vmodules|@vlib" browserui/mounted_darwin_test.v
v -enable-globals -memory-limit 10G -cc clang -d ui_custom_rendering \
  -path "$ui2_modules|.|@vmodules|@vlib" browserui/custom_test.v
```

The mounted test drives real V UI controls through AppKit. The custom test uses a
CPU command recorder, verifying read-only focus and mutation handling. Native
host-only checks are the [`browserwindow`](../../browserwindow) module tests
(`v test browserwindow/`); application policy is tested in V.
Linux window validation uses `tools/test_linux_browser.py` on Linux.
