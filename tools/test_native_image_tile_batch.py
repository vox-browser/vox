#!/usr/bin/env python3
"""Check Quartz tile batch pixels and source ownership under the memory guard."""
import argparse
from pathlib import Path
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    output = parser.parse_args().output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    root = Path(__file__).resolve().parents[1]
    source = (root / "native_capture_darwin.m").read_text()
    functions = []
    for signature in ("static void native_draw_image_part_in_context(",
                      "void native_draw_image_tiles_transformed("):
        start = source.index(signature)
        functions.append(source[start:source.index("\n}\n", start) + 2])
    (output / "native_image_tile_batch.inc").write_text("\n\n".join(functions) + "\n")
    binary = output / "native_image_tile_batch_test"
    subprocess.run(["clang", "-O2", "-Wall", "-Wextra", "-Werror", "-fobjc-arc",
                    "-I", str(output), str(root / "tools/native_image_tile_batch_test.m"),
                    "-framework", "Cocoa", "-framework", "CoreGraphics",
                    "-o", str(binary)], check=True)
    subprocess.run([str(binary)], check=True)


if __name__ == "__main__":
    main()
