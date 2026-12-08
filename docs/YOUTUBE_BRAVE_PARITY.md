# YouTube home replay against Brave

The signed-out homepage capture lives under
[Tests/Browser/Brave/archives/youtube-home-20261208](../Tests/Browser/Brave/archives/youtube-home-20261208/).
It retains 135 original HTTP responses, including page HTML, author scripts, stylesheets,
fonts, images, and the guest API responses observed in Brave 158.1.100.62. The
main HTML is 998,858 bytes with SHA-256
`986466659da30be805b75945006cd107cf3bdf00f135a9cc7498a75a53a8df28`.
The content-addressed bodies stay local alongside the tracked manifest and reference.

The pinned Brave reference comes from a fresh offline replay at 1200×800 CSS
pixels and device pixel ratio 1. It includes the guest consent prompt above
the signed-out home. A second fresh Brave replay matched all 960,000 pixels.
Brave and Vox replay the recorded responses at their original URLs, with
fresh profiles and no live forwarding. The replay verifies each delivered
body and discards response cookies. Optional requests outside the archive,
such as background update checks or media preloads, receive an offline miss.

Run the exact comparison from the repository root:

```sh
sh tools/run_v_tool.sh run_memory_bounded --limit-gib 3 \
  --lock Build/youtube-pixels-UNIQUE.lock \
  --report Build/youtube-pixels-UNIQUE-guard.json -- \
  python3 tools/youtube_home_pixels.py --output Build/youtube-pixels-UNIQUE
```

The check requires both engines to render the homepage and its consent dialog,
a stable Brave reference, and zero differing RGBA pixels. The initial Vox executable
`936e75c8d49d43cc1a82942dc77e38d895ff6edb69777dfc54acfcff6ce35d0b`
received the same main HTML and stopped with `InjectionToken(PAGE_TOKEN)`.
Its placeholder capture differed in 758,627 pixels.

Vox executable `eabb7b2edfc662c53f24779ae1a49fd3704133e43cc089dbf75d54f4fe7c1df5`
passed the initial homepage DOM readiness checks after the connection-state and
custom-element reaction fixes. The signed-out feed and navigation replaced
the placeholders. With the same archive and reference, 480,767 of 960,000
pixels differed. The Brave replay matched its reference again. The Vox image
was missing the guest consent prompt and differed in the masthead, navigation
icons, and feed sizing.

After the constructor callback and fragment selector fixes, Vox executable
`5b0f6f40aa527f1dbe54dd7193c90378a2cad2c6ff36654bcfa0d6d9ebdaac3c`
rendered the consent dialog and matched Brave's search field geometry. The
Brave reference stayed exact. The captures differed in 477,241 pixels.
Brave's dialog was 700×800 at (250, 0). Vox's was 700×460 at (250, 170).
Formatted strings had no visible text, and a player box that was hidden in
Brave appeared behind the dialog in Vox. The Vox console reported one native
script exception from an author `complete()` method masked by the image
completion property. Four SVG reftests covering script-driven image and
paint-server changes matched their references exactly on this executable.

Vox executable `98cbd3ba82b3e20c3daa6e6b0ac3043f446aa636fbbd0dc868dcde167947938f`
rendered the formatted text after the Node text-content fix. The replay
reported zero native script exceptions, and the consent dialog matched
Brave's size and position. The reference was again stable. The pixel gap
fell to 148,842 of 960,000, with 8,800 pixels differing by more than three
channel levels. A one-level difference in the gray backdrop accounted for
107,240 pixels. The largest remaining differences were in navigation icons
and the consent buttons.

The HTML `hidden` reflection fix was also exercised on executable
`1780e70f7f4a78924a45686838694fd8c3684951b2507642bcb158897ed4ea0d`.
The document completed with the same pixel gap and zero native script
exceptions. The checked-in Brave image and archive hashes matched throughout.
