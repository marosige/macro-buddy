"""Draws the two name-visibility icons of the cards (eye_on.tga / eye_off.tga, 32x32):
an eye like the one in a password field; crossed out when the name is hidden.
    python3 tools/make-eye-icons.py   (needs ImageMagick)"""
import os, subprocess
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
INK, LIGHT, MID = "#1d1a10", "#f3eedb", "#b9b199"
def eye(off):
    s = f'<path d="M3 16 Q16 3 29 16 Q16 29 3 16 Z" fill="{LIGHT}" stroke="{INK}" stroke-width="2.2" stroke-linejoin="round"/>'
    s += f'<circle cx="16" cy="16" r="5.2" fill="#6e8fb5" stroke="{INK}" stroke-width="1.8"/><circle cx="16" cy="16" r="2.2" fill="{INK}"/><circle cx="14.6" cy="14.6" r="1" fill="#fff"/>'
    if off:
        s += f'<path d="M5 6 L27 26" stroke="{INK}" stroke-width="5.6" stroke-linecap="round"/><path d="M5 6 L27 26" stroke="#e24b3a" stroke-width="3" stroke-linecap="round"/>'
    return s
for name, off in (("eye_on", False), ("eye_off", True)):
    svg = os.path.join(ROOT, "icon", name + ".svg")
    open(svg, "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">{eye(off)}</svg>')
    subprocess.check_call(["magick", "-background", "none", "-density", "768", svg, "-resize", "32x32", "-alpha", "on",
                           "-depth", "8", "-define", "tga:rle=false", "-flip", os.path.join(ROOT, name + ".tga")])
    subprocess.check_call(["magick", "-background", "none", "-density", "1536", svg, "-resize", "192x192",
                           os.path.join("/private/tmp/claude-501/s/128974304569/scratchpad", name + ".png")])
