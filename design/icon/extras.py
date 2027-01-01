"""Icon files the app-icon generator has no output for: the macOS icon set,
the Linux icon, the Android notification icon and the website's favicons.

Run after `app-icon build -c design/icon/app-icon.json`:

    python design/icon/extras.py [folder of the app-icon skill]
"""
import base64
import sys
from pathlib import Path

SKILL = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.home() / ".claude/skills/app-icon"
sys.path.insert(0, str(SKILL))
from engine import raster  # noqa: E402
from engine.build import VISIBLE, Config  # noqa: E402
from engine.svg import body  # noqa: E402

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]

config = Config(HERE / "app-icon.json")
bell = body((HERE / "icon-notification.svg").read_text(encoding="utf-8"), prefix="n-")
full, bell = raster.draw([(VISIBLE, config.icon.svg()), ("0 0 108 108", bell)])


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)


# The rounded square with its shadow, as large as other Dock and GNOME icons.
desktop = raster.centre(raster.desktop(full), 940)
for n in (16, 32, 64, 128, 256, 512, 1024):
    write(ROOT / f"macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_{n}.png",
          raster.png(raster.resize(desktop, n)))
write(ROOT / "linux/packaging/yoru.png", raster.png(raster.resize(desktop, 512)))

# 24 dp with a 1 dp margin around the drawing.
bell = raster.light_as_alpha(bell)
bell = bell.crop(bell.getbbox())
side = round(max(bell.size) * 24 / 22)
square = raster.Image.new("RGBA", (side, side), (255, 255, 255, 0))
square.paste(bell, ((side - bell.width) // 2, (side - bell.height) // 2))
for dpi, n in (("mdpi", 24), ("hdpi", 36), ("xhdpi", 48), ("xxhdpi", 72), ("xxxhdpi", 96)):
    write(ROOT / f"android/app/src/main/res/drawable-{dpi}/ic_notification.png",
          raster.png(raster.resize(square, n)))

rounded = raster.mask(full, raster.CORNER)
icons = {
    "favicon32": raster.png(raster.resize(rounded, 32)),
    "favicon64": raster.png(raster.resize(rounded, 64)),
    "appleTouch": raster.png(raster.resize(full, 180), opaque=True),
}
js = """// The app icon as the site's favicons: 32 and 64 px with rounded corners and no
// padding, so they fill the tab like other sites' icons; 180 px square for
// apple-touch-icon (iOS rounds it). Made by design/icon/extras.py.
"""
for name, data in icons.items():
    js += f"\nexport const {name} = '{base64.b64encode(data).decode()}';\n"
write(ROOT / "hosting/worker/src/icons.js", js.encode())
