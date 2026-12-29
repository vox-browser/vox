"""Exercise fractional CSS blurs through the published macOS browser at 1x.

Run under run_memory_bounded with --limit-gib 3. The RGB samples are from
Chromium 157 at 800x600, with a one-level allowance for byte rounding.
"""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from forum_news_pixels import REPO, VOX, executable_identity
from test_linux_browser import rendered_png_rows


def fixture(width, painted):
    # Keep the body at zero height. Absolutely positioned children leave
    # horizontal scroll space even when nothing paints beyond the viewport.
    return f"""<!doctype html>
<style>
body {{ margin:0; width:{width}px; background:#fea }}
div {{ position:absolute;
       filter:opacity(.6) contrast(1.4) blur(var(--sigma))
              drop-shadow(var(--shadow)) contrast(1.6) }}
i {{ display:block; float:left; height:100%; background:#235bf0 }}
i+i {{ background:#f22d20bf }}
</style>
<div style="left:369px;top:199px;width:63px;height:52px;
            --sigma:7.359375px;--shadow:-4px 5px 2px #273678b2">
  <i style="width:31px"></i><i style="width:32px"></i></div>
<div style="left:369px;top:343px;width:63px;height:65px;
            --sigma:7.359375px;--shadow:5px -4px 2px #273678b2">
  <i style="width:31px"></i><i style="width:32px"></i></div>
<div style="left:671px;top:486px;width:99px;height:78px;
            --sigma:5.046875px;--shadow:-4px 5px 2px transparent">
  <i style="width:49px"></i><i style="width:50px"></i></div>
""" + ('<b style="position:absolute;left:870px;top:24px;width:20px;height:20px;background:red"></b>'
       if painted else '')


@unittest.skipUnless(sys.platform == 'darwin', 'Requires the macOS Metal renderer')
class BlurTileTests(unittest.TestCase):
    def capture(self, width, painted=False):
        with tempfile.TemporaryDirectory(prefix='blur-tiles-', dir=REPO / 'Build') as tmp:
            page = Path(tmp) / 'index.html'
            png = Path(tmp) / 'document.png'
            page.write_text(fixture(width, painted))
            env = {k: v for k, v in os.environ.items()
                   if not k.startswith(('VOX_', 'LADYBIRD_', 'DYLD_', 'GC_'))}
            env.update(VOX_PROFILE_DIR=str(Path(tmp) / 'profile'), VOX_CAPTURE_DOCUMENT_ONLY='1',
                       LADYBIRD_SCREENSHOT_SCALE='1', LADYBIRD_SCREENSHOT_DELAY_SECONDS='0')
            subprocess.run([VOX, '--headless=screenshot', '--window-width', '800',
                            '--window-height', '684', '--screenshot', png, page],
                           env=env, check=True, timeout=60)
            w, h, channels, rows = rendered_png_rows(png.read_bytes())
            self.assertEqual((w, h), (800, 600))
            return channels, rows

    def check_pixel(self, image, x, y, rgb):
        channels, rows = image
        actual = tuple(rows[y][x * channels:x * channels + 3])
        self.assertLessEqual(max(abs(a - b) for a, b in zip(actual, rgb)), 1,
                             f'({x}, {y}) expected {rgb}, got {actual}')

    def test_shared_shadow_crops_and_horizontal_overflow(self):
        identity = executable_identity(VOX)
        narrow = self.capture(800)
        blank = self.capture(1600)
        painted = self.capture(1600, painted=True)
        self.assertEqual(executable_identity(VOX), identity)
        # These rows observe the shared crop origin and its source limit.
        self.check_pixel(narrow, 375, 261, (223, 211, 171))
        self.check_pixel(narrow, 720, 562, (209, 161, 163))
        # Offscreen paint splits the root at x=415. Empty scroll space
        # keeps the same sampling grid over the entire visible document.
        self.assertTrue(narrow == blank, 'Blank overflow changed the visible picture')
        self.check_pixel(blank, 440, 384, (236, 203, 152))
        self.check_pixel(painted, 440, 384, (233, 203, 151))


if __name__ == '__main__':
    unittest.main()
