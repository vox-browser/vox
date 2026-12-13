# Additional Linux release formats

The Debian release job produces an archive alongside each validated DEB.
Extract it and run the top-level `vox` launcher. Keep the `usr` directory
beside it. The archive includes Vox, its optional AVIF helper, desktop metadata,
notices and the Debian dependency list. Install the listed system dependencies
on a compatible host.

Use the verified DEB and its adjacent `.deb.json` receipt for other formats.
For example, on a native Linux host with the matching architecture, set
`DEB` to the package path and `RELEASE_COMMIT` to the full commit ID.

```sh
python3 tools/package_linux_formats.py "$DEB" --expected-commit "$RELEASE_COMMIT" --format appimage
```

The default format is `tar`. The optional targets are experimental. Each
requires `dpkg-deb` and the following format-specific tools.

- `appimage` uses an installed `appimagetool` and the same launcher as the archive.
- `rpm` uses `rpmbuild` with automatic ELF dependency generation. The target
  distribution must supply the binary's library versions.
- `snap` uses `snap pack` to create a development-grade classic snap.
- `flatpak` uses `flatpak-builder` and `flatpak` with the GNOME 51 SDK and
  runtime installed. The local manifest runs the headless smoke check in
  the build sandbox. Missing runtime libraries must be packaged before
  distribution. This is local scaffolding for a future Flathub submission.

The command writes artifacts and SHA-256 checksums next to the DEB. Run the
installed browser's headless and windowed tests in each target environment
before distribution. These commands do not publish releases or submit to stores.
