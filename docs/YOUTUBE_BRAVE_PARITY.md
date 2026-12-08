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

The check requires the homepage to finish rendering in both engines, a stable
Brave reference, and zero differing RGBA pixels. The initial Vox executable
`936e75c8d49d43cc1a82942dc77e38d895ff6edb69777dfc54acfcff6ce35d0b`
received the same main HTML and stopped with `InjectionToken(PAGE_TOKEN)`.
Its placeholder capture differed in 758,627 pixels.
