#!/usr/bin/env python3
"""Export platform icon sizes from assets/branding/app_logo.png.

Requires Pillow in the host Python environment. Run from any directory:
    python3 tool/generate_app_icons.py
The selected source artwork is kept unchanged.
"""
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'assets/branding/app_logo.png'
RES = ROOT / 'android/app/src/main/res'
IOS = ROOT / 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def main():
    with Image.open(SOURCE) as artwork:
        source = artwork.convert('RGB')
    if source.width != source.height:
        raise ValueError('The app logo must have a square canvas')

    for density, scale in DENSITIES.items():
        folder = RES / f'mipmap-{density}'
        folder.mkdir(parents=True, exist_ok=True)
        size = round(48 * scale)
        source.resize((size, size), Image.Resampling.LANCZOS).save(
            folder / 'ic_launcher.png', optimize=True
        )
        # Adaptive icons use a 108dp layer and a smaller visible mask.
        # Keep the complete mark inside its safe area, without pre-rounding it.
        canvas_size = round(108 * scale)
        image_size = round(96 * scale)
        layer = Image.new('RGBA', (canvas_size, canvas_size))
        inset = (canvas_size - image_size) // 2
        layer.paste(source.resize((image_size, image_size), Image.Resampling.LANCZOS),
                    (inset, inset))
        layer.save(folder / 'ic_launcher_foreground.png', optimize=True)

    adaptive = RES / 'mipmap-anydpi-v26'
    adaptive.mkdir(parents=True, exist_ok=True)
    (adaptive / 'ic_launcher.xml').write_text('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
''')
    (RES / 'values/ic_launcher_colors.xml').write_text('''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#6955CB</color>
</resources>
''')

    contents = json.loads((IOS / 'Contents.json').read_text())
    written = set()
    for entry in contents['images']:
        filename = entry['filename']
        size = round(float(entry['size'].split('x')[0]) * float(entry['scale'][:-1]))
        source.resize((size, size), Image.Resampling.LANCZOS).save(
            IOS / filename, optimize=True
        )
        written.add(filename)
    print(f'Exported {len(DENSITIES)} Android densities, adaptive icons, and {len(written)} iOS sizes.')


if __name__ == '__main__':
    main()
