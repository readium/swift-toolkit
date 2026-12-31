#!/usr/bin/env python3
"""Embeds the local images of an HTML page, to make it a single file.

Usage: embed_images.py <page.html> <output.html>

The image paths are relative to <page.html>. The images are resized and converted to JPEG with
`sips`, which is part of macOS.
"""

import base64
import html
import re
import subprocess
import sys
import tempfile
from pathlib import Path

MAX_SIZE = 1200


def data_uri(image: Path) -> str:
    with tempfile.TemporaryDirectory() as directory:
        output = Path(directory) / "image.jpg"
        info = subprocess.run(
            ["sips", "-g", "pixelWidth", "-g", "pixelHeight", str(image)],
            check=True, capture_output=True, text=True,
        ).stdout
        size = max(int(value) for value in re.findall(r"pixel\w+: (\d+)", info))
        subprocess.run(
            ["sips", "-Z", str(min(size, MAX_SIZE)), "-s", "format", "jpeg",
             "-s", "formatOptions", "75", str(image), "--out", str(output)],
            check=True, capture_output=True,
        )
        return "data:image/jpeg;base64," + base64.b64encode(output.read_bytes()).decode()


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    page, output = Path(sys.argv[1]), Path(sys.argv[2])
    missing = []
    count = 0

    def embed(match: re.Match) -> str:
        nonlocal count
        source = html.unescape(match.group(2))
        if source.startswith("data:"):
            return match.group(0)
        image = page.parent / source
        if not image.is_file():
            missing.append(source)
            return match.group(0)
        count += 1
        return match.group(1) + data_uri(image) + match.group(3)

    content = re.sub(r'(<img\b[^>]*?\bsrc=")([^"]*)(")', embed, page.read_text(encoding="utf-8"))
    if missing:
        sys.exit("Missing images: " + ", ".join(missing))
    output.write_text(content, encoding="utf-8")
    print(f"{output}: {count} images embedded, {output.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
