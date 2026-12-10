# Vox on Linux

The Linux executable uses the translated V engine, JavaScriptCoreGTK, GLib event
sources, Fontconfig/HarfBuzz, the V `cpuraster` rasterizer, and GG/Sokol's OpenGL
window. WebGL uses native EGL/GLES3 through Mesa, without ANGLE.
It does not depend on Skia.
JavaScriptCore's C API is supplied by the `javascriptcoregtk-4.1` pkg-config
package on Linux.
The desktop path is X11, including XWayland. Headless modes need no display.

## Build

On Ubuntu 24.04 or newer, install the following packages:

```sh
sudo apt-get update
sudo apt-get install build-essential clang ninja-build generate-ninja pkg-config \
    git curl ca-certificates libjavascriptcoregtk-4.1-dev libglib2.0-dev \
    libharfbuzz-dev libcurl4-openssl-dev \
    libssl-dev libegl1-mesa-dev libgles2-mesa-dev libgl1-mesa-dev libxi-dev \
    libxcursor-dev libxrandr-dev libx11-dev libasound2-dev libgc-dev \
    libfreetype-dev libfontconfig-dev libwebp-dev libpng-dev libjpeg-dev \
    fonts-liberation2 fonts-dejavu-core
```

You also need current [V](https://github.com/vlang/v) and
[V UI](https://github.com/vlang/ui) checkouts. Python 3.12 or newer is needed only for optional tests and
benchmarks. For a fresh setup, run these commands from the Vox checkout:

```sh
git clone --depth 1 https://github.com/vlang/v.git ../v
make -C ../v
git clone --depth 1 https://github.com/vlang/ui.git ../ui
export V_BIN="$(cd ../v && pwd)/v"
export UI2_SOURCE_DIR="$(cd ../ui && pwd)"
```

For existing checkouts, set `V_BIN` if V is outside `PATH` and `~/code/v/v`,
and set `UI2_SOURCE_DIR` if V UI is outside `~/.vmodules/ui` (or `$VMODULES/ui`).
Use the latest V UI: run `v up ui` for an installed module, or
`git -C "$UI2_SOURCE_DIR" pull --ff-only` for a separate checkout. The build links
that live checkout directly without copying or pinning it. CI fetches upstream
HEAD on every run and records the resolved V and V UI commit IDs in its receipt
artifacts. See the [V UI adapter guide](../tools/ui2/README.md) for focused checks.
Regex and JPEG XL decoding are implemented in V; the build requires no Rust
compiler or Cargo.
On Linux, `V_BIN` accepts a command on `PATH` (for example, `V_BIN=v`), an
absolute executable path, or a path relative to the directory from which you
invoke the build script. The build resolves that path before changing directories.

Optional `libavif-dev` enables the static sRGB AVIF helper when its pkg-config
entry is available. The helper supports image elements, CSS backgrounds and
local files; animation, embedded ICC profiles and image transformations remain
unsupported. The initial decoder checks ran on macOS; Linux runtime conformance
for this path remains unverified.

Install the GStreamer development libraries and playback plugins to enable
native video decoding in the Linux browser build.

```sh
sudo apt-get install libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev \
    gstreamer1.0-plugins-base gstreamer1.0-plugins-good gstreamer1.0-libav glib-networking
```

The build selects this backend when `gstreamer-app-1.0` and
`gstreamer-video-1.0` are available to pkg-config. GStreamer decodes on
its streaming threads and the browser presents RGBA frames through GG.
The browser stages progressive sources through its normal transport when
a browser proxy is configured. The native path also accepts local files
and direct HTTP/HTTPS media URLs.

```sh
sh build-prod-browser.sh
Build/linux/vox https://example.com
```

The build selects Linux or macOS automatically. `build-linux-browser.sh` can
also be called directly. Both builds use the current V compiler without falling
back to the compatibility compiler. The shell entrypoint prepares the native
archives and stages the compiler modules
needed by the browser. Linux defaults to the distribution's threaded Boehm
collector. `LADYBIRD_V_GC=prealloc sh build-prod-browser.sh` builds the full browser
with the production arena allocator and no collector, using the same staged
bounded-realloc and closure runtime as macOS. `LADYBIRD_V_GC=none` remains
available for ownership diagnostics, but does not enable those arenas. Native
bridges and image-codec archives stay under `Build/linux/native`, separate from macOS
objects. The browser embeds its adblock assets and needs no Ladybird checkout.
Run the production entrypoint from a regular Git checkout on `master`, as
required by the shared build supervisor. It runs `--headless-smoke` before
publishing the executable and records compiler and smoke logs under
`Build/linux/production-build/receipts/`.
The default build optimizes with `-O2`; use `VOX_LINUX_CFLAGS=-O0` for a faster
diagnostic build. Allow at least 8 GB of RAM or additional swap for the large
single-file C compilation.

Clang is the default C compiler. Set `CC=gcc` to build with GCC instead:

```sh
CC=gcc sh build-prod-browser.sh
```

## Arch Linux packages

On Arch Linux x86-64, install the build dependencies, then configure V and V UI
as described above:

```sh
sudo pacman -Syu --needed base-devel clang lld pkgconf git python libarchive zstd \
    webkit2gtk-4.1 glib2 harfbuzz curl openssl libglvnd mesa libxi libxcursor \
    libxrandr libx11 alsa-lib gc freetype2 fontconfig libwebp libpng \
    libjpeg-turbo ca-certificates ttf-dejavu \
    gst-plugins-base-libs gst-plugins-good gst-libav glib-networking
./deploy.vsh --no-publish
sudo pacman -U ./Build/deploy/vox-VERSION-1-x86_64.pkg.tar.zst
```

Deployment detects Arch and Arch derivatives through `/etc/os-release`.
`--format arch` selects it explicitly; `--format deb` retains Debian packaging.
Build on Arch itself: selecting a format does not translate another
distribution's executable or dependencies. Run deployment as a regular user;
[makepkg](https://man.archlinux.org/man/makepkg.8.en) creates the native package
from the staged production executable. Only installation needs root.

The build uses the C backend, literal V `-prod`, and one C unit. Packaging
verifies the build receipt and executable hash, strips the staged executable and
optional AVIF helper, and resolves their direct ELF dependencies to installed
Arch packages with `readelf`, `ldd` and `pacman`. Unresolved or unowned libraries
stop packaging. The archive includes `/usr/bin/vox`, `/usr/lib/vox`, the desktop
launcher, icon, license and third-party notices. The finished archive is
extracted and its executable runs `--headless-smoke` under the 3 GiB memory guard.
The adjacent `.pkg.tar.zst.json` receipt records source/package hashes, native
dependencies, sizes and guard results. Staging and guard files are removed.

`./deploy.vsh --no-publish --package-only` reuses a matching completed production
build. `--output PATH.pkg.tar.zst` selects the output. Without `--no-publish`,
deployment commits both version sources, builds the release commit in the
established release checkout, and publishes the native package to GitHub.
Arch releases leave the macOS website version pointer unchanged.

The **Arch Linux x86_64 release package** workflow accepts a source commit/tag
containing Arch deployment support. It builds in an Arch container on an x86-64
runner with pinned V and V UI revisions and the existing memory limits, installs the
package using `pacman -U`, verifies the installed executable hash, and runs
`tools/test_linux_browser.py`, including the Xvfb rendering and input checks.
It preserves the package and validation receipts as workflow artifacts; it does
not upload a GitHub release automatically.

Focused packaging regressions run with:

```sh
python3 tools/deploy_arch_test.py
```

On Arch, this also builds, extracts and executes a real package containing a
small ELF fixture. In a disposable VM without Vox installed, set
`VOX_ARCH_TEST_INSTALL=1` to test `pacman -U`, installed-file integrity and
execution through `/usr/bin/vox`; the test removes the fixture package afterwards.
This fixture checks packaging, not browser rendering or startup behavior.

Validation on 2026-11-17 used the isolated Lima `vox-arch-release` x86-64 VM,
with sources mounted from the canonical checkout. All ten Arch packaging tests
passed with `VOX_ARCH_TEST_INSTALL=1`: native archive creation/extraction,
`pacman -U`, `pacman -Qkk` (20 files, none altered), installed-command execution,
and removal all succeeded. The guest test guard exited 0 and sampled a peak of
94,388,224 bytes under its 3 GiB limit. Local deployment/release and CI-driver
regressions also passed. No full Vox browser was built or run on Arch during
these fixture checks. Full-browser validation followed for release 0.1.5.

### Release 0.1.5 validation

The native Arch browser was built from clean commit
`d51c3d575a43c8d0b5254c7b56200a2c9376a16f` with the C backend, literal V
`-prod`, and one C unit. Its [build run](https://github.com/vox-browser/vox/actions/runs/44114199850)
completed compilation, startup and cookie-persistence checks, then stopped on
the packaging tool's ELF-loader alias parsing. The [recovery run](https://github.com/vox-browser/vox/actions/runs/44119891689)
reused the hash-verified executable and original receipts with the corrected
packager. It installed the native archive using `pacman -U`, checked the installed
executable hash, and passed the complete Linux browser smoke suite: JavaScript,
DOM/events/wheel, local HTML, WebGL1/WebGL2, HTTPS verification, HTTP redirects,
Xvfb pixels, keyboard navigation, resize, process tabs and normal shutdown.
The browser guard exited 0 with a sampled peak of 1,131,094,016 bytes under its
3 GiB limit. The Arch package SHA-256 is
`0477e096dd8e667c6cc296fc0466be4532addb0e26dd88bad310a67cd73af086`.

The [Debian amd64/arm64 release run](https://github.com/vox-browser/vox/actions/runs/44110380092)
built the same clean source commit on native runners in Debian 12 containers.
Both packaged browsers passed the same browser suite and cookie-persistence
preflight. These release jobs pin V
`5a39a4d2f31fda64e7a5ee489e2a291325babcc4`, VC
`99533a7cecef5d59f7bf01ee5034f24b759ce294`, and UI2
`f18e784d96a27991974ef8cfdd25b33830a9f067`. The release compiler's checked JSON2
adapter preserves generic field pointer types when decoding narrow enums;
incompatible-pointer diagnostics remain enabled. Package checksums and runtime
provenance are attached to [release 0.1.5](https://github.com/vox-browser/vox/releases/tag/0.1.5).

For packaging-only CI recovery, dispatch the Arch workflow with the same
`release_ref` and the original `reuse_build_run` ID. It verifies the clean source
receipt, production mode, executable hash and successful original compiler/cookie
checks before repackaging, then repeats installation and browser validation.
It preserves the original evidence hashes instead of claiming a new compiler
binary identity. Packaging uses the Python process-tree memory guard directly,
so recovery does not require rebuilding V.

## Debian packages

Run the deploy script on Debian/Ubuntu to build with the C backend and literal V `-prod`,
strip the executable and optional AVIF helper, and create a native `.deb`:

```sh
sudo apt-get install dpkg-dev binutils
./deploy.vsh --no-publish
sudo apt-get install ./Build/deploy/Vox-VERSION-ARCH.deb
```

The version comes from `packaging/Info.plist`; `ARCH` is Debian's native
architecture (`amd64`, `arm64`, etc.). The package installs `vox` in `/usr/bin`,
its executable and optional helper in `/usr/lib/vox`, and a desktop launcher and
icon. Runtime library dependencies are derived from the build host with
`dpkg-shlibdeps`. Build on the oldest Debian/Ubuntu release you intend to support;
the package depends on that host's library ABIs. Packaging extracts the finished
archive and runs its stripped executable with `--headless-smoke` under the memory
guard before replacing the output. A `.deb.json` receipt records source and
package hashes, build mode, sizes and guard results.

`./deploy.vsh --no-publish --package-only` reuses a completed canonical Linux
build whose receipt proves `--backend c --prod --no-parallel-cc`. Older receipts
without the compile mode require a new build. `--output PATH.deb` selects an
output path. Without `--no-publish`, deployment follows the macOS release flow:
commit the next version, build committed sources in the release checkout and
publish a new GitHub release with the DEB. Linux releases leave the website's
macOS version/download pointer unchanged. `--website-only` is macOS-specific.

The packaging and release regressions run without a browser build:

```sh
python3 tools/deploy_linux_test.py
python3 tools/release_macos_test.py
```

Canvas 2D drawing and portable shadows use the V `cpuraster` module. Its exact
Skia ports are compared against a pinned Linux Skia only by the external
differential suite (`tools/raster_tests.py`); `tools/build_linux_skia.py` builds
that oracle and is not needed to build or run the browser.

## Run and check

The [Linux build workflow](../.github/workflows/linux-build.yml) installs the
system dependencies on Ubuntu 24.04 and builds pinned V sources with
current upstream V UI on pushes to `master` and on pull requests. Independent
Boehm and prealloc jobs each build the full browser through the normal
supervisor, run its headless smoke, and exercise its actual X11 window under Xvfb.
The prealloc job uses
`-prealloc -gc none` and `VOX_ARENA_POISON=1`, so arena retirement is checked
without a collector keeping stale payloads alive. The existing `build` check
requires both allocation jobs and the macOS native lifecycle job to pass; one
failing configuration does not cancel the others.

Focused suites run once native dependencies have built successfully, even when
the FastC production build, window smoke, or an earlier suite fails. The window
smoke still requires the newly built production binary, and any failure still
fails the aggregate gate. Parser script lifecycle and `document.write()` cases
run with both Boehm and prealloc. This keeps an application compiler error from
hiding parser, DOM, recording, and document-owner regressions. A separate fast
preflight compiles the actual tab metadata codec with FastC in both allocation
modes before the native dependencies and the full browser build; it does not substitute the C
backend for the production compiler.

The V revision is pinned to `339affce1891514d11aeb7111f579845d966a138`,
which supports the enum-attribute reflection and dynamic-array type matching
used by JSON2. The earlier pin failed first when compiling `TabColor`, then
rejected record arrays at runtime when the enum path was isolated. The preflight
round-trips the production typed metadata, including colors, record arrays,
older defaults and invalid input; the stored version-1 JSON schema is unchanged.

The workflow also runs the Linux entrypoint and smoke-harness regressions,
which can be checked without a V compiler or native development packages:

```sh
python3 tools/build_linux_browser_test.py
python3 tools/test_linux_browser_test.py
```

```sh
Build/linux/vox ./page.html
Build/linux/vox '<h1>Hello from Linux</h1>'
Build/linux/vox --headless-smoke
Build/linux/vox --headless=layout-tree ./page.html

sudo apt-get install xvfb xauth xdotool scrot
sh tools/run_v_tool.sh run_memory_bounded \
    --lock Build/linux-window-smoke.lock --report Build/linux-window-smoke.json \
    --limit-gib 3 --timeout 600 -- \
    python3 tools/test_linux_browser.py
```

Ctrl+L edits the address and Enter navigates. Back/forward, reload, page input,
and scrolling use the portable shell. JavaScriptCore remains the default engine.
The explicit `--js-engine=libjs` option keeps its existing documented limits.

The smoke test exercises startup, JavaScript DOM/events, local documents,
WebGL1/WebGL2 shaders with exact readback and canvas presentation pixels, HTTPS
with trusted and untrusted certificates, HTTP redirects, and an actual X11
window under Xvfb. It drives Ctrl+L/Enter navigation, resizes the window and
checks repainted pixels, creates and switches process tabs, closes a child tab,
and requires that child's recorded exit status to be zero. It then closes the
main window while a sibling is alive and verifies the main process exits normally
and the whole process group retires. The interactive
launch uses a private profile and ordinary window mode because screenshot mode
does not start process tabs. Missing Xvfb/input/capture tools fail the test.
It writes `Build/linux/browser-smoke/smoke.png` and the interactive logs and
captures alongside it. CI preserves these with the build receipts and
focused-test logs in separate allocator-specific artifacts, including on failure.
`--screenshot=PATH` also captures Linux windows, including browser chrome, and
exits after settling. `--screenshot-viewport-height=N` sets the document layout
viewport independently of the window height. The Cocoa-based
`capture_screenshot.sh` remains macOS-specific.

For focused V tests after building native dependencies:

```sh
python3 tools/test_linux_native.py
python3 tools/test_linux_native.py --gc none
```

Set `VOX_GG_SVG=1` to try the shared `gg.canvas` renderer for solid SVG
fills. It draws into OpenGL textures that GG presents in document order.
`python3 tools/test_linux_browser.py --gg-svg` compares the OpenGL path with
the portable path in real X11 windows using Mesa software rendering.

The production arena ownership checks use the same staged compiler runtime as
the production build, run without a collector, and poison released storage to
expose stale borrowed payloads:

```sh
VOX_ARENA_POISON=1 sh tools/run_v_tool.sh run_memory_bounded \
    --lock Build/linux-ownership-tests.lock --report Build/linux-ownership-tests.json -- \
    python3 tools/test_linux_native.py --gc prealloc \
    platform/closure_metadata_arena_test.v \
    platform/retained_arena_test.v platform/retained_arena_lifetime_test.v \
    dom/native_adoption_storage_test.v html/native_document_storage_test.v \
    layout/hosted_scene_storage_test.v layout/native_layout_retirement_test.v \
    layout/navigable_fallback_storage_test.v layout/svg_document_storage_test.v \
    layout/static_svg_scene_test.v
```

The normal gate also runs document replacement, BFCache suspension/restoration,
retained-frame release, child-document cleanup, tab-owner retirement, and pending
resource cancellation against both allocation models. These are the focused
application boundary checks:

```sh
VOX_ARENA_POISON=1 sh tools/run_v_tool.sh run_memory_bounded \
    --lock Build/linux-session-tests.lock --report Build/linux-session-tests.json -- \
    python3 tools/test_linux_native.py --gc prealloc \
    document/session_test.v document/child_storage_test.v \
    navigation/controller_test.v navigation/back_forward_cache_test.v \
    navigation/preload_cancellation_test.v browserapp/browser_tabs_test.v
```

The child-storage cases close a real hosted document, keep its commands readable
through the parent's retained frame, and require both arenas to release when the
last reader retires. Session cases cover blocked response producers and stale
completion rejection. The window smoke complements those ownership assertions
with actual process-tab and UI teardown. Linux prealloc coverage exercises the
shared ownership model and Linux backend.

The independent macOS job compiles the production Cocoa and IOSurface headers
through the existing native tests. It checks browser-view replacement and
redraw, retained frame buffers, asynchronous publication and retirement, and
preparation wake ownership. The suites exercise ARC and manual retain/release;
the publication suite also runs AddressSanitizer and UndefinedBehaviorSanitizer.
Each suite has a 3 GiB process-tree guard and a five-minute deadline, and all
failures remain required. The job preserves its logs and guard receipts even
when a suite fails.

This native-header gate does not build the full macOS browser, exercise its
process-tab lifecycle, or validate Metal pixel presentation. Those still require
a production macOS bundle and a suitable display/GPU host. The existing
`tools/test_native_browser_resize.py`, `tools/test_native_browser_keyboard.py`,
`tools/test_native_browser_tab_processes.py`, and
`tools/test_native_layer_surface.py` provide those separate checks; Linux or
Cocoa-header success must not be reported as their acceptance.

The native test runner also honors `CC`. To check the CSS color interpolation,
DOM range extraction, and WOFF2 font decoding regressions with GCC:

```sh
CC=gcc python3 tools/test_linux_native.py \
    css/color_interpolation_test.v dom/range_mutation_order_test.v gfxfont/woff_test.v
```

The runner enables V's strict C diagnostics and treats incompatible pointer
types, including callback signatures, as errors, so the compiler's normal
warning suppression cannot hide native output-parameter mismatches. Existing
const-discard diagnostics remain warnings. The JavaScriptCore and regex
boundary checks can be run separately:

```sh
python3 tools/test_linux_native.py \
    browserjs/linux_runtime_test.v browserjs/jsc_abi_test.v \
    libregex/compiled_regex_test.v libregex/ecmascript_regex_test.v
```

The port was checked on Ubuntu 24.04 ARM64: fourteen focused files passed with
Boehm, with the timer, deferred-delivery, font-discovery, JavaScriptCore and
OpenSSL compatibility files also checked without GC. The browser smoke covers
real X11 painting and keyboard navigation, in addition to HTTP/HTTPS, JavaScript,
DOM events and scrolling. Focused macOS JavaScript, native-window, address-bar,
canvas and shadow checks passed as well.

## Current platform boundary

Linux uses the existing portable painter, with retained shaped text and V
(`cpuraster`) shadows. Advanced effects implemented solely in the Cocoa painter, including
some SVG paint servers, masks and filters, remain unported. Cocoa input-method
integration and AVFoundation remain macOS-specific. The Linux video adapter
uses GStreamer. The standalone macOS video-frame extraction tool remains
platform-specific.
WebGL uses surfaceless EGL with robust GLES3 contexts for both WebGL versions.
The backend targets Mesa hardware drivers and software llvmpipe; this verification
used llvmpipe. No ANGLE headers, libraries or vendor entry points are required.
The adapter checks CPU and PBO
transfer bounds, initializes new buffer/texture/renderbuffer storage, validates
WebGL shader restrictions with the shared V frontend, and checks active vertex/index streams
before drawing. This is focused runtime coverage, not full WebGL conformance.
A GLES3 driver with robust context support is required; unsupported drivers
report context creation failure.

Run the native driver and sanitizer checks with:

```sh
python3 tools/test_webgl_gles.py --output Build/linux-webgl-gles
sh tools/run_v_tool.sh run_memory_bounded \
    --lock Build/linux-webgl.lock --report Build/linux-webgl.json --timeout 900 -- \
    python3 tools/test_linux_native.py \
    webgl/native_draw_test.v webgl/native_essl_equivalence_test.v \
    webgl/native_parameter_query_test.v
```

The native driver runner uses separate memory guards for compilation and
execution and tests both optimized and ASan/UBSan builds, including a real GLX
host window. Each native service call temporarily binds its selected GLES
context and restores the caller's GLX context and state. The host-only control
independently reproduces Mesa 25.0.7's GLX visual/config cache leak; the GLX
sanitizer cases use the narrow `libGLX_mesa.so` suppression in
`tools/native_gles_glx.lsan-suppressions`. The headless driver cases retain
unsuppressed leak checking. CI also runs the V
service cases in both allocation jobs and the browser fixture through Xvfb.
See [the Linux WebGL implementation and verification](LINUX_WEBGL_GLES.md) for
the published executable identity, results and remaining limits.

System OpenSSL 3.0 supports ordinary crypto operations; newer algorithms require
their provider versions (Argon2: 3.2+, ML-KEM/ML-DSA: 3.5+). Unsupported operations
return errors, including signature contexts an older provider cannot honor.
Linux rendering is not pixel-equivalent to the macOS screenshot suite, and
JavaScriptCoreGTK can differ in version from Apple's JavaScriptCore. Translated
code alone does not establish complete Ladybird or LibJS parity.


## VM follow-up (2026-11-12)

The existing Debian 13 ARM64 VM received the documented native dependencies.
The FreeType raster fixture compiled with current V's C backend and passed when
executed under the 3 GiB runtime guard (exit 0, sampled peak RSS 4,136,960 bytes).
This exercises native masks, including transformed glyph runs, without Skia.

The full browser did not build within the required budget. Repeated C-backend
attempts with serial generation, bounded workers and split C were stopped by
the 12 GiB aggregate RSS guard. Investigation identified V's generic-instance
checker, which forks the compiler's parsed state. A standalone check including
library instances also reached V's explicit 10 GiB compiler limit; its recorded
peak was 10,626,682,880 bytes. V's separate-process checking mode did not get the
combined build under the guard either. No memory limit was raised and no
compiler checks were disabled for a successful-build claim. Browser startup,
Xvfb rendering and keyboard navigation remain unverified for this revision.

The focused outer-shadow suite ran but failed two existing platform-dependent
byte expectations: `[241,128,35,36]` versus `[248,131,36,35]`, and red 128 versus
124. Linux selects the non-legacy RGBA pipeline while those assertions pin the
legacy output. The newly added unrounded-alpha case passed. These failures
remain open; do not describe the full Linux suite as passing.

### Completed compiler and window follow-up (2026-11-12)

The bounded build failure above is resolved. Its root cause was stale function
locals in V's late-match transform: the compiler inferred an unrelated owner
record for an interpolated UI2 string and generated an enormous object formatter.
The setup now caches a checked C compiler with each late-match function's scope
isolated. It builds from the selected V sources without editing the V checkout,
raising either memory limit, or disabling generic checks. Upstream compilers
that already contain the fix bypass this compatibility bootstrap.

The Debian 13 ARM64 VM built the full browser with this compiler. The final
window-fix executable SHA-256 was
`22d49c141dccf3a4c285d6dc31a079e27db340f8fdfe3e4ee3263760a86db772`.
The build exited 0 with a sampled aggregate peak RSS of 6,339,305,472 bytes
under the 12 GiB guard and V's 10 GiB limit. Fresh processes passed headless
JavaScript/DOM/wheel checks, local HTML, HTTP redirects, trusted HTTPS and
certificate rejection, and an 800×600 rendered screenshot.

The Xvfb lifecycle check then passed native address entry, resize/redraw at
960×720, independent process-tab startup, tab switching, retained paint, child
retirement and normal native close with complete process-group retirement.
The browser test and guard exited 0, peaking at 804,208,640 bytes under 3 GiB.
The full native-window test file also passed strict C callback/pointer checks
and execution. Sokol events now copy their 32-bit fields into GG's V event
layout on Linux; X11 titles are set only after window creation.

The six shadow tests also pass after independently verifying and pinning the
intentional native/non-native RGBA byte differences. Earlier failed attempts
above remain diagnostic history; the current Linux build and lifecycle checks
are no longer blocked by those failures. These are functional port checks,
not Brave pixel parity or a performance acceptance cohort.
