"""Renders the launcher and store icons from the SVGs in this folder.

Needs Google Chrome (headless, to rasterize the SVGs) and Pillow.
Run from the project root:

    python3 tool/brand/render_icons.py

Writes the Android mipmaps and docs/store/icon-512.png.
"""

import pathlib
import subprocess
import tempfile

from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
RES = ROOT / "android/app/src/main/res"

# Adaptive layers are 108 dp; the legacy icon is 48 dp.
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
MASTER = 1024


def rasterize(svg: pathlib.Path, out: pathlib.Path) -> Image.Image:
    """The SVG at MASTER x MASTER px, transparent where it draws nothing."""
    with tempfile.TemporaryDirectory() as tmp:
        page = pathlib.Path(tmp) / "page.html"
        page.write_text(
            "<!doctype html><html><body style='margin:0;background:transparent'>"
            f"<img src='{svg.as_uri()}' width='{MASTER}' height='{MASTER}'>"
            "</body></html>"
        )
        subprocess.run(
            [
                "google-chrome",
                "--headless=new",
                "--disable-gpu",
                "--no-sandbox",
                "--hide-scrollbars",
                "--default-background-color=00000000",
                f"--window-size={MASTER},{MASTER}",
                f"--screenshot={out}",
                page.as_uri(),
            ],
            check=True,
            capture_output=True,
        )
    return Image.open(out).convert("RGBA")


def save(image: Image.Image, size: int, path: pathlib.Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        foreground = rasterize(HERE / "ic_foreground.svg", tmp / "fg.png")
        monochrome = rasterize(HERE / "ic_monochrome.svg", tmp / "mono.png")
        legacy = rasterize(HERE / "ic_legacy.svg", tmp / "legacy.png")
        store = rasterize(HERE / "ic_store.svg", tmp / "store.png")

    for name, scale in DENSITIES.items():
        folder = RES / f"mipmap-{name}"
        save(foreground, round(108 * scale), folder / "ic_launcher_foreground.png")
        save(monochrome, round(108 * scale), folder / "ic_launcher_monochrome.png")
        save(legacy, round(48 * scale), folder / "ic_launcher.png")

    save(store.convert("RGB"), 512, ROOT / "docs/store/icon-512.png")


if __name__ == "__main__":
    main()
