# Windows build and runtime

Vox can be compiled for Windows x86-64 with current V and MinGW-w64. The build
uses the shared V UI chrome, GG/Sokol window host, V raster services,
HarfBuzz, ICU, native Mesa WGL/GLES, OpenSSL, libcurl and JavaScriptCore's C API. The Windows
window host uses Direct3D 11, with WARP software rendering when hardware device
creation fails. The fallback lives in Vox's graphics adapter; the shared V and
Sokol installations do not need changes.
The V graphics adapter also supplies shaders that consume GG's column-major
projection and texture matrices correctly in HLSL, including the font atlas.

WebGL1 and WebGL2 share Linux's bounded GLES3 adapter and WebGL ESSL
validation, using Mesa's native WGL ES profiles for robust contexts. The browser window
continues to use D3D11. No ANGLE headers, libraries or vendor calls are required.
This backend's current validation is recorded in
[the Windows WebGL report](WINDOWS_WEBGL_GLES.md).

The native `build_browser.vsh`/`x.imp` browser flow remains release scaffolding.
Use the dedicated helper below for this compilation path.
There is no Windows installer or update feed yet; the shared release version
remains in `packaging/version.txt`.

## Release ZIP

Pushing a version tag (`0.1.9` or `v0.1.9`, including the tag that
`deploy.vsh` creates with its GitHub release) runs
`.github/workflows/windows-release-package.yml`. The tag must match
`packaging/version.txt`. The workflow builds the tagged commit natively in
MSYS2 with the Linux release's pinned V, vc and V UI revisions
(`tools/build_linux_release_ci.py`) and runs `build_windows_browser` with the
pinned Playwright WebKit JavaScriptCore (`tools/windows_webkit.json`, checked by
archive and DLL SHA-256). `tools/package_windows_release.py` then writes
`Vox-VERSION-windows-x64.zip` containing `Vox.exe`, Mesa's EGL/GLES/WGL runtime,
JavaScriptCore with its ICU and MSVC runtime, and every MinGW DLL they import.
Mesa takes precedence over WebKit's ANGLE `libEGL`/`libGLESv2`, and an import
that is neither packaged nor a Windows system library fails the package.
`--headless-smoke` must pass from the extracted ZIP with only the Windows
system directories on `PATH` before the ZIP is attached to the tag's release.
A manual dispatch rebuilds an existing tag; it publishes only when requested.
To check a pushed commit before tagging it, dispatch with `source_ref`; that
run builds, packages and smoke-tests the commit but never publishes:

```sh
gh workflow run windows-release-package.yml -f source_ref="$(git rev-parse HEAD)"
```

Tags only run the workflow if their commit contains it.

## Checkout limitation

Some archived `pixel_tests/` fixture paths contain `:` or `?`, which Windows
cannot check out. Use a sparse checkout for a native build:

```sh
git clone --no-checkout https://github.com/vox-browser/vox.git vox
cd vox
git sparse-checkout init --no-cone
git sparse-checkout set '/*' '!/pixel_tests/'
git checkout master
```

The excluded directory holds visual-test archives, not production source.
Cross-compilation from the canonical macOS or Linux checkout also avoids this
filesystem restriction. The [README](../README.md#building) shows native dependency
installation and the one-time environment setup followed by `v .`.

## Dependencies and native build

Install current V, the latest upstream V UI and the MinGW development
packages. Use `v install ui` for a new installation and `v up ui` to update it.
The [V UI adapter guide](../tools/ui2/README.md) also covers separate checkouts.
In an MSYS2 UCRT64 shell, the native packages are:

```sh
pacman -S --needed mingw-w64-ucrt-x86_64-toolchain mingw-w64-ucrt-x86_64-pkgconf \
  mingw-w64-ucrt-x86_64-icu \
  mingw-w64-ucrt-x86_64-harfbuzz mingw-w64-ucrt-x86_64-freetype \
  mingw-w64-ucrt-x86_64-openssl \
  mingw-w64-ucrt-x86_64-curl
```

Provide a Windows `JavaScriptCore.dll` and its runtime dependencies. The
[Playwright WebKit distribution](https://github.com/microsoft/playwright/blob/main/packages/playwright-core/browsers.json)
contains a Windows WebKit build with this DLL. `prepare_windows_jsc.vsh` checks
the actual DLL's x86-64 export table against every C API declared by Vox before
creating its MinGW import library. It does not substitute a JavaScript engine.

From the repository, with V and MinGW compiler tools on PATH:

```sh
sh tools/run_v_tool.sh build_windows_browser \
  --javascriptcore-dll C:/path/to/webkit/JavaScriptCore.dll \
  --output C:/path/to/output/Vox.exe
```

The helper downloads matching Mesa development files and the x64 MinGW runtime
from `mesa-dist-win`, pinned by version and SHA-256 in `tools/windows_mesa.json`.
It verifies both archives and prepares a separate `vox-mesa-egl.pc`; it never
uses ANGLE's import libraries. MSYS2's standard Mesa package disables EGL/GLES
and cannot replace this dependency. `curl` and `7zz` or `7z` must be on `PATH`.
`SEVENZIP` can select a different archive tool. On Windows, use 7-Zip's native
`7z.exe`: the helper starts it directly, and MSYS2's `p7zip` `7z` is a shell
script that Windows cannot start that way.

Install `libEGL.dll`, `libGLESv2.dll`, `libgallium_wgl.dll`, `opengl32.dll` and their matching
runtime dependencies from `Build/deps/windows/mesa/release-mingw/x64` beside
Vox, or make them discoverable on its DLL search path. Remove old ANGLE EGL/GLES
DLLs beside the executable: Windows searches that directory before `PATH`.
The WGL loader must be beside the Gallium DLL. Vox requires a robust Mesa GLES
context instead of silently using an ordinary context or ANGLE. Include the
package's `dxil.dll` when using Mesa's D3D12 driver.
Keep the current compiler's C++/exception/pthread runtimes; do not replace them
with older DLLs from another dependency package. Mesa can use its available
hardware drivers or software rendering; set `GALLIUM_DRIVER=llvmpipe` for the
focused software-rendering check.

Set `V_BIN`, `UI2_SOURCE_DIR`, `CC`, `CXX`, `AR`, `OBJDUMP` or `DLLTOOL` to
override tool discovery. V UI is linked directly from the current checkout.
V UI and compiler compatibility modules need permission to create symlinks;
Windows Developer Mode supplies this for ordinary user accounts. Keep the native
dependency DLL directories on PATH, or install their
DLLs beside Vox.
JavaScriptCore's dependencies must come from its matching WebKit distribution.
On a fresh Windows installation, also install Microsoft's
[Visual C++ v14 x64 Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist)
for JavaScriptCore's MSVC runtime imports (`MSVCP140` and `VCRUNTIME140`).
The GCC runtime DLLs must match the compiler used for Vox's native bridges.
An older `libstdc++-6.dll` can load successfully itself while lacking an export
required by Vox, such as GCC 16's `__cxa_thread_atexit`. For a cross compiler,
locate its C++ and exception runtimes with:

```sh
x86_64-w64-mingw32-gcc -print-file-name=libstdc++-6.dll
x86_64-w64-mingw32-gcc -print-file-name=libgcc_s_seh-1.dll
```

Use that toolchain's `libwinpthread-1.dll` too, rather than mixing compiler
runtime versions from a different dependency distribution.

HTTPS document/resource requests and native Fetch use Windows' certificate
store by default. The OpenSSL-backed MinGW libcurl needs
[`CURLSSLOPT_NATIVE_CA`](https://curl.se/libcurl/c/CURLOPT_SSL_OPTIONS.html);
Vox also clears libcurl's compiled Unix-style CA file/directory defaults so a
portable installation does not require `C:/etc/ssl/certs/ca-bundle.crt`.
Certificate and hostname verification remain enabled. A supplied CA bundle
remains authoritative; native Fetch takes it from `SSL_CERT_FILE` and rejects
missing or invalid files.

## Cross-compilation from macOS or Linux

Install the `x86_64-w64-mingw32` toolchain. Supply Windows development packages
in a sysroot containing `mingw64/include`, `mingw64/lib` and `mingw64/lib/pkgconfig`.
Use target libraries and headers throughout; host libraries cannot link into
a Windows executable. The cross compiler supplies its own C runtime headers.

The following builds inside the repository's memory guard:

```sh
sh tools/run_v_tool.sh run_memory_bounded \
  --lock Build/windows-build-UNIQUE.lock --report Build/windows-build-UNIQUE.json -- \
  sh tools/run_v_tool.sh build_windows_browser \
    --deps-root Build/deps/windows \
    --javascriptcore-dll /path/to/webkit/JavaScriptCore.dll \
    --output /tmp/Vox.exe
```

Remove the job's guard lock and report when it completes. Native archives and
the import library remain under `Build/deps/windows`. The helper prepares
native bridges and V UI, then runs the equivalent of:

```sh
windows_v=$(sh tools/run_v_tool.sh prepare_windows_gc)
ui2_modules=$(sh tools/run_v_tool.sh prepare_ui2 "$windows_v")
"$windows_v" -b c -memory-limit 10G -prod -no-prod-options -enable-globals -gc boehm -d vox_require_gc \
  -os windows -arch amd64 -cc x86_64-w64-mingw32-gcc \
  -d ui_custom_rendering -d sokol_d3d11 -d vox_gg_svg \
  -path "$PWD|$ui2_modules|@vmodules|@vlib" -o /tmp/Vox.exe .
```

`-prod` includes embedded resources in the executable. Without it, startup can
try to reopen files such as the public suffix list from the build machine's
source checkout. `-no-prod-options` retains the existing C optimization level.
Add `--console` to the helper when capturing startup diagnostics: V's GUI entry
point otherwise reopens stdout and stderr on a console or `NUL`.

Use `--opengl` to build the experimental Sokol OpenGL window and set
`VOX_GG_SVG=1` at launch to exercise the shared `gg.canvas` SVG path renderer.
Canvas checks the window's current context for OpenGL 4.3 and shader storage
buffers in both shader stages. A window below that capability uses portable
SVG rasterization. WGL drivers can return the requested version or a
compatible newer one. [WGL context creation](https://registry.khronos.org/OpenGL/extensions/ARB/WGL_ARB_create_context.txt)

The standard build uses the D3D11 window with its WARP fallback. Both window
backends can replay supported SVG fills and strokes through the same CPU
rasterizer and texture cache that Linux uses. The OpenGL build tries the GG
Canvas GPU renderer first when enabled.

The Windows browser uses V's bundled Boehm collector. Without collection,
temporary page and frame allocations can accumulate for the process lifetime.
Scoped `-prealloc` remains unavailable. Use the build helper when cross-compiling.
Some V versions silently omit Boehm for a Windows target on another host.
For affected V3 versions the helper builds a private compiler in the user cache
that allows MinGW to compile V's bundled collector. The installed compiler
stays unchanged. The browser's `vox_require_gc` check rejects builds that
still omit the collector.

### Hacker News memory check

Run the following from a Windows shell with the browser's runtime DLLs
available. Use a new profile directory for each run.

```sh
gcc -municode -std=gnu11 -O2 -Wall -Wextra -Werror tools/test_windows_hn_memory.c \
  -o hn-memory.exe -luser32 -lgdi32 -lpsapi
guard.exe 900000 3072 hn.out hn.err C:/tests/hn-memory.exe C:/tests/Vox.exe C:/tests/hn-profile
```

The driver opens live Hacker News with JavaScript enabled. It checks the
document title, reports working set and private committed bytes every ten
seconds for one minute, and requires a clean close. Each private-byte sample
must stay below 1 GiB. This regression threshold is separate from the 3 GiB
job limit. Private commit and total working set differ from Task Manager's
private working set. For an offline check, append an absolute path to the
archived HN HTML with its sibling resources. The driver enables file navigation
only for that private fixture profile.

#### Windows 11 VM check, 2026-12-15

The MinGW production build with Boehm GC (SHA-256
`35162ae5da4f128c6e2456f3500fd703719dd5cbc4ad73c8157eca894ace1279`)
ran the archived `Tests/Browser/Brave/hn-home-instructions` homepage and
its sibling resources from a local file with JavaScript enabled. With a
3 GiB job limit and a 3,600,000 ms startup and test allowance, all seven
samples passed. At 60 guest seconds after title detection the browser used
342,024,192 bytes of working set and 585,932,800 bytes of private commit.
The browser and guard exited 0. Earlier cold launches timed out before
sampling, so this run used a local disk copy of the executable.

A fresh launch with the same guard limit and a separate profile visibly
rendered the story list. Windows `tasklist` reported 477,528, 360,880,
361,296 and 361,416 KiB of working set at roughly three guest minute
intervals. The console closed during manual shutdown, so the longer run
has no confirmed exit code.

The live site failed certificate verification in this VM. The earlier
collector-free build also stayed below 1 GiB during its one-minute
offline sample and failed the clean-close check. These diagnostics do
not reproduce the reported 7 GB or establish a live-site reduction.

### Idle frames and the RAM label

Sokol calls the Windows frame function at every display refresh. With Direct3D
11, Vox still services timers, scripts and resources there, but replays the
page only after input, a browser chrome request, a changed document (including
an animation step), or a scroll or size change. Other frames keep the displayed image:
`Present` runs with `DXGI_PRESENT_TEST`, and the loop waits for input for up to
8 ms instead of a vertical blank. A repaint at least every 500 ms bounds stale
portable chrome. The tab loading icon steps every 80 ms because each step
replays the page.

Set `VOX_DISABLE_IDLE_FRAME_SKIP=1` to replay every frame for comparison, and
`VOX_IDLE_FRAME_DIAGNOSTICS=1` (or a file path) to log drawn and skipped frames
and replay time once per second. Replays reuse unchanged gradient and box-shadow
rasters; `VOX_DISABLE_PORTABLE_BACKGROUND_REUSE=1` rasterizes gradients again.
The status bar's RAM label shows the process working set.

`hn-memory.exe` accepts another page and its exact document title, and reports
CPU time with each memory sample:

```sh
hn-memory.exe C:/tests/Vox.exe C:/tests/new-profile https://vlang.io/ "V — The V Programming Language"
```

### Platform limitations

Process tab grouping uses the existing in-process fallback. Dedicated script
worker processes, RequestServer socket event delivery and native video decoding
remain unavailable. Compiling an
executable does not establish Windows runtime or rendering conformance.

## Focused native checks

`tools/test_windows_native.c` exercises reservation, commitment, decommitment
and zero-filled recommitment, socket readiness and queued wakeups, Windows
argument quoting. Compile it with MinGW,
then run it on Windows:

```sh
gcc -std=gnu11 -Wall -Wextra -Wno-unused-function -Werror \
  -o windows-native-tests.exe tools/test_windows_native.c -lws2_32
./windows-native-tests.exe
```

The existing `libjs/stack_info_test.v`, `libgc/primitive_storage_test.v`,
`platform/native_timer_test.v`, `platform/native_deferred_test.v` and
`browsernet/websocket_test.v` cover the corresponding shared behavior. Run
compiled test binaries with the repository's 3 GiB runtime guard on hosts that
support it. Cross-compiling a test binary only verifies compilation.

For Windows itself, build the job-object guard and its integration checks:

```sh
gcc -municode -std=gnu11 -O2 -Wall -Wextra -Wno-unused-function -Werror \
  -o runtime-guard.exe tools/windows_runtime_guard.c
gcc -municode -std=gnu11 -O2 -Wall -Wextra -Werror \
  -o guard-tests.exe tools/test_windows_runtime_guard.c
runtime-guard.exe 60000 3072 guard-tests.out guard-tests.err \
  C:/path/to/guard-tests.exe C:/path/to/runtime-guard.exe
```

The guard sets a kernel job committed-memory limit before resuming the child,
kills remaining descendants on close and enforces a timeout. Its JSON receipt
records the child exit, timeout and job memory counters. This is a different
metric from the host Python guard's sampled process-tree RSS. The integration
checks exercise Unicode/quoted arguments, both output streams, exit propagation,
timeout termination and a rejected allocation above the job limit.

Check mixed SVG pattern tiles from the interactive Windows desktop with the
built browser and its DLLs available:

```sh
python tools/test_windows_svg_pattern_tiles.py C:/path/to/Vox.exe \
  --guard C:/path/to/runtime-guard.exe --output Build/windows-pattern-tiles
```

The check serves a delayed PNG from loopback, launches fresh guarded
windows with the portable SVG group cache enabled and disabled, and
compares the captured document pixels. It records both child exits, the
browser and adjacent DLL hashes, and the SVG cache diagnostics. Pass
`--nested` to run both nested bitmap fixtures, including the case that
checks tile reuse after the bitmap arrives.

Run the portable gradient, rounded raster image, video poster and canvas
pixel checks from the same desktop using this command.

```sh
python tools/test_windows_portable_replay.py C:/path/to/Vox.exe \
  --guard C:/path/to/runtime-guard.exe --output Build/windows-portable-replay
```

The checks use the Linux fixtures and pixel assertions. Each fresh window
runs inside a 3 GiB job with a private profile. The runner compares gradient
ramps against full raster output and checks cached clipping against uncached
replay. The canvas checks cover delayed Canvas 2D and WebGL initialization,
subsequent WebGL frames, texture upload reuse, and transformed canvases and
video posters. Pass `--canvas-only` to run those checks separately. The
runner records captures, logs, guard receipts and input hashes.

Run the same runner with `--gg-svg-d3d11` against the standard D3D11
browser. It enables `VOX_GG_SVG=1` for solid, linear-gradient, concentric
radial, strictly contained focal and internally tangent SVG fills and
strokes. It checks cache hits, paint order, gradient ramps, and the color
and transparency outside a tangent.

Use `--gg-svg` against an `--opengl` browser with the
staged Mesa WGL DLLs and `GALLIUM_DRIVER=llvmpipe`. It checks Canvas draws
and texture cache hits, then forces Mesa GL 4.2 and compares the fallback
pixels with the portable reference.

Run the graphics check on the interactive Windows desktop, also through the
3 GiB guard:

```sh
gcc -std=gnu11 -O2 -Wall -Wextra -Werror -o graphics-test.exe \
  tools/test_windows_graphics.c -ld3d11 -ldxgi -ldxguid -luser32
runtime-guard.exe 180000 3072 graphics.out graphics.err C:/path/to/graphics-test.exe
```

It creates the same Direct3D device/swap-chain adapter used by Sokol, clears a
render target and checks the pixels read back from it with both the default
driver and explicit WARP. Check GG's projection and font pipelines separately:

```sh
ui2_modules=$(sh tools/run_v_tool.sh prepare_ui2)
v -memory-limit 10G -prod -no-prod-options -enable-globals -gc none \
  -os windows -arch amd64 -cc gcc -d sokol_d3d11 -subsystem console \
  -path "$PWD|$ui2_modules|@vmodules|@vlib" \
  -file-list native/graphics_windows.c.v,native/paint.v \
  -o projection-smoke.exe tools/windows_graphics_smoke.v
runtime-guard.exe 180000 3072 projection.out projection.err \
  C:/path/to/projection-smoke.exe C:/path/to/projection.png
python tools/check_windows_graphics_smoke.py C:/path/to/projection.png
```

The D3D11 smoke test checks pitched BGRA8 and RGBA8 texture transfers
and verifies Canvas pixels for solid rectangles, blended fills, curved
paths, winding rules, path clipping, multisample reloads and solid strokes.
The analytic shape checks cover a fractional rectangle, mixed rounded
corners, a translated and clipped gradient oval, and a hollow rounded stroke.
The analytic clip checks cover a fractional rectangular hole in solid
fills, a rounded intersect clip on a gradient wedge fill, and a fractional
intersect clip on a tessellated stroke.
The gradient checks cover linear bounds, wedges and strokes, and radial
fills and strokes. They exercise reflected tiling, a hard stop, paint
opacity, a contained focal circle and a repeating tangent point focus.
The saved-layer checks cover translated nested layers, premultiplied
blending, fractional and rounded intersect clips, and a fractional
difference clip. The test also checks recovery after a rejected document
image color conversion. Filtered image checks compare pixels after
bilinear scaling, mip blending, repeat sampling and rounded clipping.

For the OpenGL variant, prepare the current Canvas adapter before building
the same smoke tool. This opens a GL 4.3 window, checks the shared solid
fills and SVG gradient stroke pixels, and then captures the projection
and font checks.
Use the staged Mesa WGL DLLs beside the executable for a software run.

```sh
ui2_modules=$(sh tools/run_v_tool.sh prepare_ui2)
v -memory-limit 10G -prod -no-prod-options -enable-globals -gc none \
  -os windows -arch amd64 -cc gcc -subsystem console \
  -path "$PWD|$ui2_modules|@vmodules|@vlib" \
  -file-list native/graphics_windows.c.v,native/paint.v \
  -o opengl-smoke.exe tools/windows_graphics_smoke.v
GALLIUM_DRIVER=llvmpipe runtime-guard.exe 240000 3072 opengl.out opengl.err \
  C:/path/to/opengl-smoke.exe C:/path/to/opengl.png
python tools/check_windows_graphics_smoke.py C:/path/to/opengl.png
```

The PNG checker uses Pillow and can run on the host after copying the PNG out
of the VM. It checks rectangle positions, full areas, colors and text coverage.
The Windows CI workflow runs both GG modes with the same job-object guard and
uploads the screenshots, compiler logs, and guard receipts. The OpenGL run uses
the pinned Mesa WGL runtime with llvmpipe and also checks the Canvas SVG stroke.
[Windows workflow](../.github/workflows/windows-build.yml)

Run the same Canvas SVG probe offscreen on macOS or Linux to compare Metal
or EGL with Windows WGL. It checks the gradient endpoints and midpoint,
the transparent pixels outside the stroke, and padding in the BGRA readback.

```sh
ui2_modules=$(sh tools/run_v_tool.sh prepare_ui2)
v -b c -memory-limit 10G -enable-globals -gc none \
  -path "$PWD|$ui2_modules|@vmodules|@vlib" \
  run tools/windows_graphics_smoke.v --offscreen
```

The browser fixture
`Tests/Browser/Windows/smoke.html` separately checks page rendering, a script
mutation and a clickable DOM event target.

## Initial compilation checks on 2026-11-08

The macOS workspace cross-compiled the full browser with `-os windows -arch
amd64`, MinGW GCC 16.2.0 and the helper above. Compilation and its 12 GiB memory
guard both exited zero. The resulting file is a Windows x86-64 PE32+ GUI
executable, with SHA-256
`f6b084528bbb0d7eac12f0d5b397e63ad5ef71c422ac5adae11b8d253ad3501d`.

All five shared test files listed above and
`webgl/native_diagnostic_queries_test.v` compiled and executed successfully on
macOS with `-gc none` and guarded runtimes. The Windows native smoke program
compiled and linked with warnings treated as errors; its panic-handoff checks
also executed on macOS. The modified Skia bridges passed macOS C++ syntax
checks. Those initial checks did not execute the Windows binaries.

The build scaffolding's help is available with
`v run build_browser.vsh --help`. Regex now uses the translated V compiler and
VM; no Rust toolchain or regex archive is needed. Frozen source records can be
checked with [the V reference checker](../tools/REFERENCE_CORPORA.md). The native
smoke program was compiled and linked again after removing the obsolete Rust
panic handoff; this change has not been executed in Windows.

## Windows VM verification on 2026-11-08

The existing Windows 11 Enterprise Evaluation VM (10.0.26200.9711) executed
the full x86-64 GUI browser, with four virtual CPUs and 8 GiB RAM under QEMU
TCG. The final executable is installed at `C:\vox-runtime\Vox.exe`, with SHA-256
`8534d2c99448d24894f2f6449fa99e2c9b7b7d091ff2dd2bae0d56b50cfb80ce`.
Its hash was checked inside the guest before and after the browser runs.

Fresh processes passed `--headless-smoke` and a normal interactive launch.
The local fixture rendered correctly, displayed its script-updated
"JavaScript passed" text, and changed it to "Click passed" after an actual
mouse click. The normal window also loaded and saved its default bookmarks
successfully after the Windows atomic-replacement fix.

The native memory/socket tests, runtime-guard integration tests, default and
WARP Direct3D pixel readback, GG projection/color/text checks, and atomic
profile-replacement tests all executed successfully in Windows. The profile
tests also executed successfully on macOS. Browser and focused Windows test
processes ran under 3 GiB job limits; the VM and cross-compilers used the
host's 12 GiB RSS guard.

The [verification receipt](WINDOWS_VM_VERIFICATION_20261108.json) records the
executable and DLL identities, commands, exits, memory receipts and earlier
runtime failures. The [Windows desktop capture](windows/windows-vm-click-20261108.png)
shows the normal browser window after the click. These are functional smoke
checks of the pinned build; the platform limitations listed above still apply.
The VM shut down cleanly after the checks; the tested runtime remains installed.


## VM follow-up (2026-11-12)

A fresh C-backend cross-build without Skia was launched in the existing Windows
11 x86-64 QEMU VM. Its executable SHA-256 was
`2047393cf0d542e44bc22f9f75ad76e4193ee1800303aa507f6f4a3801d7358e`.
A fresh `--headless-smoke` process passed DOM mutation, JavaScript click,
wheel routing and ordinary-element wheel listeners: browser/guest guard exit 0,
peak job committed memory 410,357,760 bytes under the 3 GiB limit.

A normal launch of `Tests/Browser/Windows/smoke.html` in a private profile rendered
the fixture, displayed “JavaScript passed” and changed to “Click passed” after
native mouse input. Its private APPDATA contained only the update-check opt-out
so a machine-level update dialog would not obscure this check. Closing the
window then stopped responding; cleanup forcibly terminated its verified
process (PID 6672). This does **not** establish clean window shutdown. The earlier
launch with the update dialog timed out after 600 seconds (guest exit 124,
peak committed memory 1,000,751,104 bytes). Keep both results when assessing the
port. The host VM guard subsequently reached its 3,600-second limit and stopped
QEMU (exit -9); this also prevents treating the whole VM run as acceptance.

### Shutdown fix and repeated VM checks (2026-11-12)

The close hang was traced to libcurl cleanup in a pthread TLS destructor on
Windows. A resolver join there ran under the Windows loader lock and blocked
JavaScriptCore thread initialization. Windows now creates and releases its
curl multi handle on the requesting thread; Unix retains per-worker reuse.
The native regression fixture checks failed initialization and completed
transfer cleanup on the caller's thread. It passes on macOS and Windows.

A fresh full browser executable with SHA-256
`fcd41ff121cb11c8302c90865186480322f43cb7b02e5b51baa758cad126d088`
passed `--headless-smoke` (exit 0, peak job committed memory 418,938,880 bytes).
A separate private-profile window rendered the JavaScript fixture, accepted
native mouse input to display “Click passed”, and closed normally (browser and
guest guard exit 0, peak 768,286,720 bytes). Both used a 3 GiB guest limit. The
cross-build passed its 12 GiB host guard, peaking at 6,892,617,728 bytes.

That historical runtime at `C:\vox-fixed-runtime` included the former shader
compiler dependencies plus their
matching MinGW runtime DLLs. The earlier missing-DLL/entry-point launches and
pre-fix timeout above remain failed attempts; they are not passing shutdown
checks. These results cover this executable's headless, click and close paths,
not cross-browser pixel equivalence or every Windows interaction.

### Native input, resize and file URL check (2026-11-12)

The next full C-backend executable includes the Sokol event adapter and the
shared file URL decoder. In the same Windows 11 VM, a fresh private-profile
process passed rendered-pixel checks, native mouse input and JavaScript mutation,
resize/redraw at 960×720, and Ctrl+L / Enter navigation to a `file:///C:/…` URL
containing an escaped space, query and fragment. Normal window close returned
browser exit 0; the guest guard also exited 0 without a timeout, at a peak
743,100,416 bytes under its 3 GiB limit. The full cross-build completed with
host guard exit 0, peaking at 8,046,133,248 bytes. Its SHA-256 was
`b6ca164391b6ad11918f495fb05359339f875cfba019fe1498aecc6ac6995047`,
verified on both host and guest. The VM then shut down normally; its host
guard exited 0 after 11,997.79 seconds, with a sampled aggregate peak RSS of
11,255,578,624 bytes under 12 GiB.

The interactive check is reproducible with `tools/test_windows_browser.c`:

```sh
x86_64-w64-mingw32-gcc -std=c11 -Wall -Wextra -Werror -municode \
  tools/test_windows_browser.c -o test-windows-browser.exe -luser32 -lgdi32
runtime-guard.exe 600000 3072 browser.out browser.err \
  test-windows-browser.exe C:/path/to/vox2.exe C:/private/windows-fixtures
```

Run it on the interactive desktop with an empty `VOX_PROFILE_DIR`, matching
runtime DLLs on `PATH`, and update checking disabled in that private profile.
The driver raises its browser window before reading desktop pixels, and emits
physical scan codes for shortcuts, matching Sokol's Win32 input boundary.
The startup fixture checks gradient endpoint colors, an even-odd hole, and
the width and gap of a dashed, non-scaling SVG stroke.
Earlier driver attempts failed because the window was obscured or keyboard
scan codes were absent; these attempts remain local evidence. The earlier
900-second browser timeout is also retained and is not a passing close check.
These smoke checks validate this build's window lifecycle and navigation; they
do not establish Windows pixel equivalence with Brave.

## Windows JavaScriptCore initialization

The Windows JavaScriptCore DLL also requires initialization of WTF's main run
loop. Its public context-creation API initializes threading without creating
that loop. BrowserJS initializes it on the application thread during module
startup, before worker agents can create contexts. It requires the pinned DLL's
`WTF::initializeMainThread` export and reports a missing export at startup.
WebKit's [initializer](https://github.com/WebKit/WebKit/blob/main/Source/WTF/wtf/MainThread.cpp)
creates the loop used by its memory-pressure timers.

The native regression loads the actual deployment DLL, exercises the timer
constructor that previously crashed, repeats initialization, and verifies that
a worker does not replace the main thread or its loop:

```sh
gcc -municode -std=c11 -O2 -Wall -Wextra -Werror \
  browserjs/runtime_bootstrap_windows_test.c -o jsc-bootstrap-test.exe
runtime-guard.exe 180000 3072 jsc-bootstrap.out jsc-bootstrap.err \
  C:/path/to/jsc-bootstrap-test.exe C:/path/to/JavaScriptCore.dll
```

## Native WebGL checks

The Windows CI workflow runs `tools/native_gles_test.c` on Windows with the
pinned Mesa runtime. It checks both WebGL versions, shader pixels and rejection,
original shader source, robust context flags, zero-initialized resources,
CPU/PBO bounds, errors and context ownership, and loaded Mesa modules. Run the
same check in an MSYS2 UCRT64 shell after preparing dependencies:

```sh
sh tools/run_v_tool.sh prepare_windows_mesa
mkdir -p Build/windows-webgl
runtime-guard.exe 300000 12288 compile.out compile.err \
  "$(cygpath -w "${V_BIN:-$(command -v v)}")" \
  -b c -memory-limit 10G -subsystem console \
  -o Build/windows-webgl/native-gles.exe tools/native_gles_driver.v
export PATH="$MINGW_PREFIX/bin:$PWD/Build/deps/windows/mesa/release-mingw/x64:$PATH"
export GALLIUM_DRIVER=llvmpipe
runtime-guard.exe 180000 3072 native.out native.err \
  "$(cygpath -w "$PWD/Build/windows-webgl/native-gles.exe")"
```

The interactive browser driver accepts the unchanged shared WebGL fixture as
an optional additional command-line argument. After its startup, click, resize and
address-entry checks it verifies the author's successful shader/readback title,
all 8,192 displayed canvas pixels, a loaded Mesa driver and clean browser exit:

```sh
runtime-guard.exe 600000 3072 browser.out browser.err \
  test-windows-browser.exe C:/path/to/Vox.exe C:/private/windows-fixtures \
  C:/path/to/vox2/Tests/Browser/Native/webgl-smoke.html
```

Compilation alone does not execute either test. Use a fresh executable/profile,
record executable and dependency hashes, and keep the browser/guard receipts.

For an explicit live HTTPS check, append the URL and its expected document
title after the WebGL fixture:

```sh
runtime-guard.exe 1200000 3072 browser-live.out browser-live.err \
  test-windows-browser.exe C:/path/to/Vox.exe C:/private/fresh-windows-fixtures \
  C:/path/to/vox/Tests/Browser/Native/webgl-smoke.html \
  https://vlang.io/ 'V — The V Programming Language'
```

This mode keeps the local input and WebGL pixel checks, then navigates through
the address bar and requires the expected document title, with only Vox's
build suffix permitted. Error-page titles that merely contain that text fail.
HTTP URLs and empty expected titles are rejected. Local fixture titles keep
their two-minute limit; the opt-in live page gets ten minutes for network,
style and font loading on software-emulated Windows. Live navigation is opt-in;
the native title-matching regression test runs in Windows CI without network
access. A matching live title establishes document identity, not full-page
pixel equivalence or complete author-script support.

To diagnose a browser that stays alive after a startup, input, navigation or
close failure, set `VOX_WINDOWS_FAILURE_DUMP` to a unique `.dmp` path in an
existing private output directory. The driver captures thread stacks and thread
information before failure cleanup terminates the active child. The older
`VOX_WINDOWS_CLOSE_DUMP` flag remains supported for close failures only.
The driver still fails; dump capture never supplies a successful test result.
It loads Windows' system DbgHelp only when requested and refuses to overwrite
an existing dump. Capture errors are logged alongside the original failure.

The native capture regression creates a sleeping fixture process, captures a
startup failure, verifies the actual minidump header and both thread streams,
and checks that the legacy close flag preserves an existing file. Windows CI
runs it through the 3 GiB job guard. It does not execute Vox:

```sh
gcc -municode -std=c11 -O2 -Wall -Wextra -Werror \
  tools/test_windows_close_dump.c -luser32 -lgdi32 -o close-dump-test.exe
runtime-guard.exe 180000 3072 close-dump.out close-dump.err \
  C:/path/to/close-dump-test.exe C:/private/fresh-close-test.dmp
```

The isolated HTTPS regression uses a temporary private CA without installing
it into Windows' trust store. From an MSYS2 UCRT64 shell with Python and
OpenSSL installed:

```sh
gcc -municode -std=gnu11 -O2 -Wall -Wextra -Wno-unused-function -Werror \
  tools/test_windows_https.c -lcurl -lpthread -o https-test.exe
python tools/test_windows_https.py --guard runtime-guard.exe \
  --test https-test.exe --output C:/private/fresh-https-results
```

It requires rejection of untrusted roots, wrong hostnames and a missing
explicit CA file, plus a successful request with the explicit test CA. Windows
CI runs these deterministic cases. Add `--live-url https://vlang.io/` to check
public HTTPS against Windows roots as well. The native child receives a 3 GiB
job-object limit and a four-minute timeout; the fixture deletes its temporary
keys and certificates after the run.
