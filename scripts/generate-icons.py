#!/usr/bin/env python3
"""Genera el icono de LibreVoice para todas las plataformas a partir de un único diseño.

Los diseños están aquí, en SVG (DESIGN elige el activo):
  telefono  auricular blanco + ondas de voz verde menta sobre degradado azul
  voz       burbuja blanca con forma de onda de voz sobre degradado menta-azul
  llamada   auricular blanco + forma de onda de voz verde menta sobre degradado azul noche (activo)
El script escribe los SVG maestros en app/branding/ y rasteriza cada variante:

  iOS       AppIcon.appiconset (cuadrado a sangre, sin alfa: App Store lo exige)
  macOS     AppIcon.appiconset (plantilla de Apple: cuadrado redondeado de 824 px con sombra)
  Linux     linux/packaging/icons/hicolor (variante redondeada sin sombra, PNG + SVG; scripts/package-linux.sh)
  Android   icono adaptativo (fondo vectorial + primer plano + monocromo para iconos temáticos)
            y los PNG heredados de mipmap-*
  Windows   runner/resources/app_icon.ico
  Tiendas   app/branding/play-store-icon.png (512 px, sin alfa)

Requisitos: rsvg-convert (brew install librsvg) y Pillow (pip install pillow).
Uso: ./scripts/generate-icons.py [--design voz] [--preview muestra.png]
"""

import argparse
import io
import json
import shutil
import subprocess
import sys
from collections.abc import Callable
from dataclasses import dataclass
from pathlib import Path

try:
    from PIL import Image
except ImportError:
    sys.exit("Falta Pillow: pip install pillow")

if not shutil.which("rsvg-convert"):
    sys.exit("Falta rsvg-convert: brew install librsvg (o apt install librsvg2-bin)")

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "app"
BRANDING = APP / "branding"

# Diseños disponibles. El activo es DESIGN; --design permite probar otro sin cambiar el código.
# Los azules derivan del color semilla de la app (0xFF0B5FFF, lib/main.dart).
DESIGN = "llamada"


@dataclass(frozen=True)
class Design:
    bg_top: str
    bg_bottom: str
    defs: str  # <defs> extra que usa el glifo
    glyph: Callable[[bool], str]  # glifo en 1024x1024; True = versión de un solo color (blanco)


HANDSET = """
    <path d="M 341 410 A 300 300 0 0 0 614 683" fill="none" stroke="#FFFFFF" stroke-width="124"
          stroke-linecap="round"/>
    <g fill="#FFFFFF">
      <rect x="282" y="252" width="176" height="226" rx="84" transform="rotate(-10 370 365)"/>
      <rect x="542" y="572" width="226" height="176" rx="84" transform="rotate(10 655 660)"/>
    </g>"""


def telefono_glyph(mono: bool) -> str:
    """Auricular blanco y ondas de voz verde menta, centrados ópticamente."""
    waves = "#FFFFFF" if mono else "#7CF0D4"
    return f"""
  <g transform="translate(-78 100)">{HANDSET}
    <g fill="none" stroke="{waves}" stroke-width="66" stroke-linecap="round">
      <path d="M 604 296 A 128 128 0 0 1 728 420"/>
      <path d="M 612 150 A 270 270 0 0 1 874 412"/>
    </g>
  </g>"""


def llamada_glyph(mono: bool) -> str:
    """Auricular blanco con una forma de onda de voz verde menta a su derecha."""
    bars = "#FFFFFF" if mono else "#34E0B0"
    return f"""
  <g transform="translate(-90 60)">{HANDSET}
    <g stroke="{bars}" stroke-width="58" stroke-linecap="round">
      <line x1="640" y1="300" x2="640" y2="400"/>
      <line x1="730" y1="230" x2="730" y2="470"/>
      <line x1="820" y1="290" x2="820" y2="410"/>
      <line x1="910" y1="325" x2="910" y2="375"/>
    </g>
  </g>"""


VOZ_BUBBLE = (
    "M 300 230 H 724 A 140 140 0 0 1 864 370 V 610 A 140 140 0 0 1 724 750 H 430 "
    "L 282 852 Q 256 868 262 838 L 290 748 A 140 140 0 0 1 160 610 V 370 A 140 140 0 0 1 300 230 Z"
)
VOZ_BARS = """
    <line x1="332" y1="450" x2="332" y2="530"/>
    <line x1="422" y1="390" x2="422" y2="590"/>
    <line x1="512" y1="330" x2="512" y2="650"/>
    <line x1="602" y1="410" x2="602" y2="570"/>
    <line x1="692" y1="460" x2="692" y2="520"/>"""


def voz_glyph(mono: bool) -> str:
    """Burbuja blanca con una forma de onda de voz; en monocromo, la onda se recorta de la burbuja."""
    if mono:
        body = (
            f'<path fill="#FFFFFF" mask="url(#voz-cut)" d="{VOZ_BUBBLE}"/>'
        )
    else:
        body = (
            f'<path fill="#FFFFFF" d="{VOZ_BUBBLE}"/>'
            f'<g stroke="url(#voz-bars)" stroke-width="64" stroke-linecap="round">{VOZ_BARS}</g>'
        )
    return f'<g transform="translate(0 -24)">{body}</g>'


VOZ_DEFS = f"""
  <linearGradient id="voz-bars" gradientUnits="userSpaceOnUse" x1="300" y1="0" x2="724" y2="0">
    <stop offset="0" stop-color="#0B5FFF"/>
    <stop offset="1" stop-color="#0B9E86"/>
  </linearGradient>
  <mask id="voz-cut" maskUnits="userSpaceOnUse" x="0" y="0" width="1024" height="1024">
    <rect width="1024" height="1024" fill="#FFFFFF"/>
    <g stroke="#000000" stroke-width="64" stroke-linecap="round">{VOZ_BARS}</g>
  </mask>"""

DESIGNS = {
    "telefono": Design("#3B86FF", "#0A3FD0", "", telefono_glyph),
    "voz": Design("#12C79A", "#0B6FC9", VOZ_DEFS, voz_glyph),
    "llamada": Design("#1E3A8A", "#0B1435", "", llamada_glyph),
}


def svg(body: str, defs: str = "") -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">\n'
        f"<defs>{defs}\n</defs>{body}\n</svg>\n"
    )


def scaled(inner: str, scale: float) -> str:
    """Escala el contenido respecto al centro del lienzo."""
    off = 512 * (1 - scale)
    return f'<g transform="translate({off:g} {off:g}) scale({scale:g})">{inner}</g>'


SHADOW = """
  <filter id="shadow" x="-20%" y="-20%" width="140%" height="140%">
    <feGaussianBlur stdDeviation="14"/>
  </filter>"""

# Android adaptativo: lienzo de 108 dp; la máscara puede recortar hasta un círculo de 66 dp.
ADAPTIVE_SCALE = 0.74


def templates(d: Design) -> dict[str, str]:
    """SVG de cada plataforma para un diseño."""
    defs = d.defs + f"""
  <linearGradient id="bg" x1="0" y1="0" x2="0.4" y2="1">
    <stop offset="0" stop-color="{d.bg_top}"/>
    <stop offset="1" stop-color="{d.bg_bottom}"/>
  </linearGradient>"""
    return {
        # Cuadrado a sangre: iOS (el sistema aplica la máscara), Play Store.
        "icon.svg": svg(f'<rect width="1024" height="1024" fill="url(#bg)"/>{d.glyph(False)}', defs),
        # Plantilla de macOS (Big Sur en adelante): 824x824 en (100,100), radio ~185, sombra suave.
        "icon-macos.svg": svg(
            '<rect x="100" y="112" width="824" height="824" rx="185" fill="#000" opacity="0.28" filter="url(#shadow)"/>'
            '<rect x="100" y="100" width="824" height="824" rx="185" fill="url(#bg)"/>'
            + scaled(d.glyph(False), 824 / 1024),
            defs + SHADOW,
        ),
        # Windows y PNG heredados de Android: cuadrado redondeado con poco margen.
        "icon-rounded.svg": svg(
            '<rect x="40" y="40" width="944" height="944" rx="210" fill="url(#bg)"/>'
            + scaled(d.glyph(False), 944 / 1024),
            defs,
        ),
        "icon-android-foreground.svg": svg(scaled(d.glyph(False), ADAPTIVE_SCALE), defs),
        "icon-android-monochrome.svg": svg(scaled(d.glyph(True), ADAPTIVE_SCALE), defs),
        "icon-android-background.svg": svg('<rect width="1024" height="1024" fill="url(#bg)"/>', defs),
    }


def android_background_xml(d: Design) -> str:
    """Fondo del icono adaptativo como vector (mismo degradado: de arriba-izquierda hacia abajo)."""
    return f"""<?xml version="1.0" encoding="utf-8"?>
<!-- Generado por scripts/generate-icons.py: no editar a mano. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:aapt="http://schemas.android.com/aapt"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <path android:pathData="M0,0h108v108h-108z">
        <aapt:attr name="android:fillColor">
            <gradient
                android:type="linear"
                android:startX="0"
                android:startY="0"
                android:endX="43.2"
                android:endY="108"
                android:startColor="{d.bg_top}"
                android:endColor="{d.bg_bottom}" />
        </aapt:attr>
    </path>
</vector>
"""


ANDROID_ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<!-- Generado por scripts/generate-icons.py: no editar a mano. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
"""

ANDROID_DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def render(svg_text: str, size: int) -> Image.Image:
    png = subprocess.run(
        ["rsvg-convert", "-w", str(size), "-h", str(size), "-f", "png"],
        input=svg_text.encode(),
        capture_output=True,
        check=True,
    ).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def render_big(svg_text: str, size: int) -> Image.Image:
    """Renderiza a 1024 y reduce: en tamaños pequeños Lanczos da bordes más limpios que cairo."""
    if size >= 256:
        return render(svg_text, size)
    return render(svg_text, 1024).resize((size, size), Image.LANCZOS)


def save_png(img: Image.Image, path: Path, opaque: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if opaque:
        img = img.convert("RGB")
    img.save(path, optimize=True)


def appiconset(folder: Path, svg_text: str, opaque: bool) -> None:
    contents = json.loads((folder / "Contents.json").read_text())
    done = set()
    for entry in contents["images"]:
        name = entry.get("filename")
        if not name or name in done:
            continue
        points = float(entry["size"].split("x")[0])
        px = round(points * int(entry["scale"].rstrip("x")))
        save_png(render_big(svg_text, px), folder / name, opaque)
        done.add(name)


def preview(t: dict[str, str], out: Path) -> None:
    """Hoja de muestra: macOS, iOS, Android (círculo y squircle), tema monocromo y tamaños pequeños."""
    from PIL import ImageDraw

    def masked(img: Image.Image, shape: str, pos: tuple[int, int]):
        m = Image.new("L", img.size, 0)
        box = (0, 0, img.size[0] - 1, img.size[1] - 1)
        if shape == "circle":
            ImageDraw.Draw(m).ellipse(box, fill=255)
        else:
            ImageDraw.Draw(m).rounded_rectangle(box, img.size[0] * 0.225, fill=255)
        return img, pos, m

    sheet = Image.new("RGBA", (1200, 330), "#E4E7EC")
    sheet.alpha_composite(render(t["icon-macos.svg"], 240), (10, 10))
    sheet.paste(*masked(render(t["icon.svg"], 200), "squircle", (260, 30)))
    # Android: 108 dp de lienzo, se ven 72 dp tras la máscara.
    full = render(t["icon-android-background.svg"], 300)
    full.alpha_composite(render(t["icon-android-foreground.svg"], 300))
    visible = full.crop((50, 50, 250, 250))
    sheet.paste(*masked(visible, "circle", (480, 30)))
    sheet.paste(*masked(visible, "squircle", (700, 30)))
    mono = render(t["icon-android-monochrome.svg"], 300).crop((50, 50, 250, 250))
    themed = Image.new("RGBA", mono.size, "#D6E3FF")
    themed.paste(Image.new("RGBA", mono.size, "#1B3A73"), (0, 0), mono.split()[3])
    sheet.paste(*masked(themed, "circle", (920, 30)))
    x = 20
    for size in (16, 24, 32, 48, 64):
        sheet.alpha_composite(render_big(t["icon-macos.svg"], size), (x, 260))
        x += size + 24
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--design", choices=DESIGNS, default=DESIGN, help=f"diseño (por defecto {DESIGN})")
    parser.add_argument("--preview", type=Path, metavar="PNG", help="sólo escribe una hoja de muestra")
    args = parser.parse_args()
    design = DESIGNS[args.design]
    t = templates(design)
    if args.preview:
        preview(t, args.preview)
        print(f"Muestra de '{args.design}' en {args.preview}")
        return

    BRANDING.mkdir(exist_ok=True)
    for name, text in t.items():
        (BRANDING / name).write_text(text)
    FULL_BLEED, MACOS, ROUNDED = t["icon.svg"], t["icon-macos.svg"], t["icon-rounded.svg"]
    ANDROID_FG, ANDROID_MONO = t["icon-android-foreground.svg"], t["icon-android-monochrome.svg"]

    save_png(render(FULL_BLEED, 1024), BRANDING / "icon-1024.png", opaque=True)
    save_png(render(FULL_BLEED, 512), BRANDING / "play-store-icon.png", opaque=True)

    appiconset(APP / "ios/Runner/Assets.xcassets/AppIcon.appiconset", FULL_BLEED, opaque=True)
    appiconset(APP / "macos/Runner/Assets.xcassets/AppIcon.appiconset", MACOS, opaque=False)

    res = APP / "android/app/src/main/res"
    for density, factor in ANDROID_DENSITIES.items():
        folder = res / f"mipmap-{density}"
        save_png(render_big(ROUNDED, round(48 * factor)), folder / "ic_launcher.png")
        save_png(render_big(ANDROID_FG, round(108 * factor)), folder / "ic_launcher_foreground.png")
        save_png(render_big(ANDROID_MONO, round(108 * factor)), folder / "ic_launcher_monochrome.png")
    (res / "drawable/ic_launcher_background.xml").write_text(android_background_xml(design))
    (res / "mipmap-anydpi-v26").mkdir(exist_ok=True)
    (res / "mipmap-anydpi-v26/ic_launcher.xml").write_text(ANDROID_ADAPTIVE_XML)

    # Cada tamaño del .ico se renderiza aparte (Pillow usa la imagen del tamaño exacto si existe).
    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    frames = [render_big(ROUNDED, s) for s in sizes]
    ico = APP / "windows/runner/resources/app_icon.ico"
    frames[-1].save(ico, format="ICO", sizes=[(s, s) for s in sizes], append_images=frames[:-1])

    # Linux (paquetes .deb/.rpm, Flathub): tema hicolor con la variante redondeada, sin la sombra de macOS.
    hicolor = APP / "linux/packaging/icons/hicolor"
    for s in [16, 24, 32, 48, 64, 128, 256, 512]:
        save_png(render_big(ROUNDED, s), hicolor / f"{s}x{s}/apps/ec.nethome.librevoice.png")
    (hicolor / "scalable/apps").mkdir(parents=True, exist_ok=True)
    (hicolor / "scalable/apps/ec.nethome.librevoice.svg").write_text(ROUNDED)

    print(f"Iconos generados con el diseño '{args.design}'.")


if __name__ == "__main__":
    main()
