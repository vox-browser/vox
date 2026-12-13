#!/usr/bin/env python3
"""Run Clang for LibJS and retain the generated C beside its library receipt."""

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


CLANG = "/usr/bin/clang"
COMMON_C_FLAGS = ("-std=c11", "-fno-strict-aliasing")
C_FLAGS = ("-O2", *COMMON_C_FLAGS)
BULK_C_FLAGS = ("-O0", *COMMON_C_FLAGS)
FAST_ISEL_C_FLAGS = ("-O0", "-mllvm", "-global-isel=0", "-mllvm", "-fast-isel=1", *COMMON_C_FLAGS)
SUPPORTED_C_FLAGS = (C_FLAGS, BULK_C_FLAGS, FAST_ISEL_C_FLAGS)
CAPTURE_DIR = "VOX_LIBJS_NATIVE_CAPTURE_DIR"


def digest(path):
    with path.open("rb") as handle:
        return hashlib.file_digest(handle, "sha256").hexdigest()


def captured_source(directory, library_sha):
    batch = directory / library_sha
    receipt = json.loads((batch / "receipt.json").read_bytes())
    flags = tuple(receipt["c_flags"])
    if receipt["library_sha256"] != library_sha or flags not in SUPPORTED_C_FLAGS:
        raise ValueError(f"Capture receipt differs from native library {library_sha}")
    return batch / "code.c", receipt["source_sha256"], flags


def capture_compile(arguments, directory):
    if sys.platform != "darwin":
        raise ValueError("Native compiler capture requires macOS")
    flags = tuple(arguments[:-4])
    if flags not in SUPPORTED_C_FLAGS or arguments[-4] != "-dynamiclib" or arguments[-2] != "-o":
        raise ValueError("Expected the LibJS macOS native compiler arguments")
    source, output = Path(arguments[-3]), Path(arguments[-1])
    if source.name != "code.c" or output.name != "code.dylib":
        raise ValueError("Expected the LibJS code.c and code.dylib paths")
    directory.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".capture-", dir=directory) as scratch:
        stage = Path(scratch) / "batch"
        stage.mkdir()
        saved = stage / "code.c"
        shutil.copyfile(source, saved)
        source_sha = digest(saved)
        subprocess.run([CLANG, *arguments], check=True)
        if digest(source) != source_sha:
            raise ValueError("Generated C changed during compilation")
        library_sha = digest(output)
        receipt = dict(source_sha256=source_sha, library_sha256=library_sha, c_flags=list(flags))
        (stage / "receipt.json").write_text(json.dumps(receipt, indent=2) + "\n")
        target = directory / library_sha
        try:
            stage.rename(target)
        except OSError:
            # An identical compile can publish first. Reuse only its verified capture.
            if (not target.is_dir() or json.loads((target / "receipt.json").read_bytes()) != receipt
                    or digest(target / "code.c") != source_sha):
                raise


def main():
    location = os.environ.get(CAPTURE_DIR)
    if not location:
        print(f"Set {CAPTURE_DIR} to a private capture directory", file=sys.stderr)
        return 1
    try:
        capture_compile(sys.argv[1:], Path(location))
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print(f"libjs_capture_native_compiler: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
