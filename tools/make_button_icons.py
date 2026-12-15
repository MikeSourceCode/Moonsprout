#!/usr/bin/env python3
"""Draws the Xbox-style controller button icons (original artwork, plain SVG) into art/buttons/.
Run:  python3 tools/make_button_icons.py      Edit the colours or shapes here, then run it again."""
import os
OUT = os.path.join(os.path.dirname(__file__), "..", "art", "buttons")
os.makedirs(OUT, exist_ok=True)

DARK, RING, LIGHT, MID = "#1a1c1f", "#5b6068", "#f2f2f2", "#8b9099"
GREEN, RED, BLUE, YELLOW = "#6dc72e", "#f0443a", "#3d9be9", "#f5c518"

# Bold letters as strokes in a 0..40 wide, 0..60 tall box.
LETTERS = {
    "A": "M5 58 L20 4 L35 58 M10 38 H30",
    "B": "M7 4 V56 M7 4 H21 Q33 4 33 17 Q33 29 21 29 H7 M21 29 Q36 29 36 43 Q36 56 21 56 H7",
    "X": "M5 4 L35 56 M35 4 L5 56",
    "Y": "M5 4 L20 30 L35 4 M20 30 V56",
    "L": "M8 4 V56 H34",
    "R": "M7 4 V56 M7 4 H21 Q34 4 34 17 Q34 30 21 30 H7 M20 30 L34 56",
    "T": "M4 5 H36 M20 5 V56",
}

def svg(w, h, body):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>\n'
            % (w, h, w, h, body))

def letter(ch, cx, cy, scale, color, sw=9):
    return ('<path d="%s" transform="translate(%.1f %.1f) scale(%.3f) translate(-20 -30)" fill="none" stroke="%s" '
            'stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round"/>' % (LETTERS[ch], cx, cy, scale, color, sw))

def disc(cx=64, cy=64, r=60):
    return ('<circle cx="%d" cy="%d" r="%d" fill="%s" stroke="%s" stroke-width="5"/>' % (cx, cy, r, DARK, RING))

def write(name, w, h, body):
    with open(os.path.join(OUT, name + ".svg"), "w") as f:
        f.write(svg(w, h, body))

# Face buttons: dark disc, bold coloured letter.
for ch, col in (("A", GREEN), ("B", RED), ("X", BLUE), ("Y", YELLOW)):
    write(ch.lower(), 128, 128, disc() + letter(ch, 64, 66, 1.22, col, 11))

# Bumpers: a wide rounded bar with the letters.
for side in ("L", "R"):
    body = '<rect x="4" y="22" width="152" height="68" rx="32" fill="%s" stroke="%s" stroke-width="5"/>' % (DARK, RING)
    body += letter(side, 50, 56, 0.72, LIGHT, 7.5) + letter("B", 108, 56, 0.72, LIGHT, 7.5)
    write(side.lower() + "b", 160, 112, body)

# Triggers: a tall tapered shape with the letters.
for side in ("L", "R"):
    body = '<path d="M20 12 H140 Q152 12 150 28 L142 94 Q140 104 128 104 H32 Q20 104 18 94 L10 28 Q8 12 20 12 Z" fill="%s" stroke="%s" stroke-width="5"/>' % (DARK, RING)
    body += letter(side, 56, 58, 0.72, LIGHT, 7.5) + letter("T", 106, 58, 0.72, LIGHT, 7.5)
    write(side.lower() + "t", 160, 112, body)

# Stick clicks: a thumb-stick seen from above, with L or R.
for side in ("L", "R"):
    body = disc() + '<circle cx="64" cy="64" r="42" fill="#2c2f34" stroke="%s" stroke-width="4"/>' % MID
    body += '<circle cx="64" cy="64" r="30" fill="none" stroke="%s" stroke-width="3" stroke-dasharray="4 5"/>' % RING
    body += letter(side, 64, 66, 0.62, LIGHT, 8)
    write(side.lower() + "3", 128, 128, body)

# D-pad: a cross; the pressed arm is bright.
def dpad(active):
    arms = {"up": (46, 8, 36, 52), "down": (46, 68, 36, 52), "left": (8, 46, 52, 36), "right": (68, 46, 52, 36)}
    tri = {"up": "64,18 52,38 76,38", "down": "64,110 52,90 76,90", "left": "18,64 38,52 38,76", "right": "110,64 90,52 90,76"}
    body = '<circle cx="64" cy="64" r="60" fill="%s" stroke="%s" stroke-width="5"/>' % (DARK, RING)
    body += '<rect x="46" y="46" width="36" height="36" fill="#6b717b"/>'
    for k, (x, y, w, h) in arms.items():
        body += '<rect x="%d" y="%d" width="%d" height="%d" rx="8" fill="%s"/>' % (x, y, w, h, "#ffffff" if k == active else "#6b717b")
    if active:
        body += '<polygon points="%s" fill="%s"/>' % (tri[active], DARK)
    return body
write("dpad", 128, 128, dpad(None))
for k in ("up", "down", "left", "right"):
    write("dpad_" + k, 128, 128, dpad(k))

# Start (menu): three lines.   Back (view): two overlapping windows.
body = disc() + "".join('<rect x="34" y="%d" width="60" height="9" rx="4.5" fill="%s"/>' % (y, LIGHT) for y in (40, 59, 78))
write("start", 128, 128, body)
body = disc()
body += '<rect x="30" y="46" width="44" height="34" rx="5" fill="none" stroke="%s" stroke-width="7"/>' % LIGHT
body += '<rect x="54" y="38" width="44" height="34" rx="5" fill="%s" stroke="%s" stroke-width="7"/>' % (DARK, LIGHT)
write("back", 128, 128, body)
print("wrote", len(os.listdir(OUT)), "icons to", os.path.abspath(OUT))
