# Test window placement

On macOS, `--screenshot`, `capture_screenshot.sh` and `compare_screenshots.sh`
render offscreen by default. Vox keeps its native canvas and event loop while
the desktop stays clear and the foreground app keeps its focus. Use
`--headless=screenshot` with `--screenshot` to require this mode when launching a
specific binary. An older binary exits before opening a window.

The load benchmark launches Vox and Brave headless by default and records the
mode in its summary. Use `--windowed` when intentionally measuring desktop
windows. Keep the mode fixed across timing comparisons.

For a visible screenshot, set `VOX_SHOW_TEST_WINDOW=1`. The window opens in
the top-right corner of the display away from the pointer when separate
displays are connected. With one display or mirrored displays, it opens
in the top-right corner of that workspace.

For other windowed tests and visual checks, launch with `VOX_TEST_WINDOW=1`:

```sh
VOX_TEST_WINDOW=1 Build/v/Vox.app/Contents/MacOS/Vox ./page.html
```

Test startup preserves the foreground application. The requested document
viewport is unchanged, and screenshots still capture the native content view.
Interactive launches use their ordinary window behavior.

Run the focused native placement and background-capture check with:

```sh
sh tools/test_window_placement.sh
```
