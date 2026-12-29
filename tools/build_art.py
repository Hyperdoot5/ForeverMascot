"""Draws every mascot's pictures (media/*.tga) and Art.lua, which tells the addon how the parts fit together.

Needs:  py -m pip install pillow numpy, and cairosvg or (on Windows, where cairosvg finds no Cairo) resvg-py
Run:    py -I tools/build_art.py [names]       (from the addon folder)
        With names, only pictures whose names start with one of them are drawn: the two renderers round edges a bit
        differently, and this leaves the other pictures as they are. Art.lua is always written.

Everything is drawn on one 200x200 canvas with the face around 100,131. Nib's shapes and colours are the desktop
Nib's original desktop-pet design commissioned by the project owner; the vector shapes and colors are embedded here. The other Classic characters are original designs. A mascot is a shell, two ears, one arm and one
foot per colour; faces, hats and effects are shared. The addon turns and moves the parts.
"""
import colorsys
import io
import math
import os
import re
import struct
import sys

import numpy as np
from PIL import Image

try:
    from cairosvg import svg2png
except (ImportError, OSError):  # OSError: cairosvg is there, but the Cairo library isn't
    import resvg_py

    def svg2png(bytestring):
        return bytes(resvg_py.svg_to_bytes(svg_string=bytestring.decode()))

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DARK = "#3a2420"
ONLY = tuple(sys.argv[1:])


# ---------------------------------------------------------------- small drawing helpers

def oval(x, y, rx, ry, color, opacity=1, turn=0):
    return (f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{color}" opacity="{opacity}" '
            f'transform="rotate({turn} {x} {y})"/>')


def fill(d, color, opacity=1):
    return f'<path d="{d}" fill="{color}" opacity="{opacity}"/>'


def stroke(d, color, width, opacity=1):
    return (f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{width}" stroke-linecap="round" '
            f'stroke-linejoin="round" opacity="{opacity}"/>')


def box(x, y, w, h, r, color, opacity=1):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{color}" opacity="{opacity}"/>'


def star(x, y, r, color):
    return fill(f"M{x},{y-r}Q{x},{y} {x+r},{y}Q{x},{y} {x},{y+r}Q{x},{y} {x-r},{y}Q{x},{y} {x},{y-r}Z", color)


def shade(name, top, middle, bottom):
    return (f'<defs><linearGradient id="{name}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{top}"/>'
            f'<stop offset=".55" stop-color="{middle}"/><stop offset="1" stop-color="{bottom}"/></linearGradient></defs>')


def plate(color="#ffeddb", cheek="#f2a389"):
    return oval(100, 131, 42, 29, color) + oval(69, 138, 7, 4.5, cheek, .75) + oval(131, 138, 7, 4.5, cheek, .75)


# ---------------------------------------------------------------- the characters

def nib():
    return {
        "bead": (129, 33), "mark": (92, 21), "head": (84, 74, -30), "ears": ((70, 92), (134, 88)),
        "shell": shade("a", "#ec9672", "#dc7853", "#c4603f")
        + fill("M100,180C64,180 44,158 44,130C44,100 74,86 87,58C93,45 106,34 125,35C117,45 116,56 122,67"
               "C132,86 156,100 156,130C156,158 136,180 100,180Z", "url(#a)")
        + stroke("M91,66C96,54 102,47 111,43", "#ffffff", 5, .32),
        "earl": fill("M76,104C52,102 34,84 32,62C56,64 78,74 86,92Z", "#d06d49")
        + fill("M70,94C56,90 45,80 42,71C55,74 67,81 74,90Z", "#f4bfa2"),
        "earr": fill("M126,100C150,98 168,80 170,58C146,60 124,72 116,88Z", "#d06d49")
        + fill("M132,90C146,86 157,76 160,67C147,70 135,77 128,86Z", "#f4bfa2"),
        "arm": oval(0, 0, 9, 15, "#c4603f"), "foot": oval(0, 0, 15, 8, "#a94d31"),
        "plate": plate(),
    }


def morel():
    spots = "".join(oval(x, y, rx, ry, "#efe3f6", .92, t) for x, y, rx, ry, t in
                    ((60, 76, 10, 8, -20), (92, 52, 12, 9, -6), (126, 66, 11, 9, 14), (150, 88, 7, 6, 25), (108, 84, 6, 4.5, 0)))
    return {
        "bead": (112, 24), "mark": (143, 21), "head": (64, 56, -32), "ears": ((56, 112), (144, 112)),
        "shell": shade("a", "#f6ead9", "#ead8c0", "#d5bb9b") + shade("b", "#9a7cc4", "#7d5dac", "#644692")
        + fill("M62,96C54,120 46,136 48,152C51,172 74,180 100,180C126,180 149,172 152,152C154,136 146,120 138,96Z", "url(#a)")
        + fill("M50,96C70,108 130,108 150,96L146,110C124,117 76,117 54,110Z", "#c9ae90", .55)
        + stroke("M100,40C100,32 104,27 112,25", "#8d6fb8", 6)
        + fill("M24,92C24,56 58,34 100,34C142,34 176,56 176,92C176,106 146,104 100,104C54,104 24,106 24,92Z", "url(#b)")
        + stroke("M42,74C50,58 64,48 78,44", "#ffffff", 5, .28) + spots,
        # Little leaves at the sides of the stem.
        "earl": fill("M58,116C42,118 28,110 24,98C40,94 54,102 60,112Z", "#8fb36a") + stroke("M54,112C46,108 38,103 31,101", "#6f944c", 2),
        "earr": fill("M142,116C158,118 172,110 176,98C160,94 146,102 140,112Z", "#8fb36a") + stroke("M146,112C154,108 162,103 169,101", "#6f944c", 2),
        "arm": oval(0, 0, 8.5, 14, "#d9c2a4"), "foot": oval(0, 0, 14, 7.5, "#b99a78"),
        "plate": plate("#fff6ea"),
    }


def wick():
    return {
        "bead": (100, 34), "mark": (134, 23), "head": (74, 66, -14), "ears": ((56, 96), (144, 96)),
        "shell": shade("a", "#fbeecb", "#f1d79c", "#dcae66")
        + stroke("M100,68V52", "#5a4638", 4)
        + fill("M100,12C112,26 118,34 117,42C116,53 109,58 100,58C91,58 84,53 83,42C82,34 90,27 100,12Z", "#f08a3c")
        + fill("M100,24C107,33 110,38 110,44C109,51 105,54 100,54C95,54 91,51 90,44C90,38 94,33 100,24Z", "#ffd071")
        + fill("M52,80C52,64 74,62 100,62C126,62 148,64 148,80V160C148,176 126,180 100,180C74,180 52,176 52,160Z", "url(#a)")
        + oval(100, 73, 42, 8.5, "#fff7df")
        + fill("M52,80C56,86 62,86 64,94C66,104 66,112 71,112C76,112 74,98 78,92C82,87 88,88 92,86C80,85 62,84 52,80Z", "#fff7df")
        + fill("M148,80C144,86 140,86 138,92C136,100 137,104 133,104C128,104 130,94 126,89C122,86 116,87 112,86C124,85 138,84 148,80Z", "#fff7df")
        + stroke("M60,120V150", "#ffffff", 5, .4),
        # The candle holder's handles.
        "earl": stroke("M56,108C36,108 34,88 48,86", "#b98a4a", 7), "earr": stroke("M144,108C164,108 166,88 152,86", "#b98a4a", 7),
        "arm": oval(0, 0, 8.5, 14, "#e6bf78"), "foot": oval(0, 0, 15, 7.5, "#b98a4a"),
        "plate": plate("#fffaf0"),
    }


def pebble():
    return {
        "bead": (100, 32), "mark": (134, 23), "head": (74, 64, -16), "ears": ((62, 84), (138, 84)),
        "shell": shade("a", "#aab4bf", "#8b96a3", "#6c7784")
        + fill("M70,64C82,54 120,53 132,63C146,74 158,104 158,132C158,162 140,180 100,180C60,180 42,162 42,132C42,104 55,76 70,64Z", "url(#a)")
        + fill("M70,64C82,54 120,53 132,63C139,69 145,78 149,88C141,96 136,84 128,90C120,97 114,82 104,87C94,93 90,82 80,90"
               "C72,96 62,92 54,86C58,77 64,69 70,64Z", "#8fb05c")
        + fill("M76,64C88,57 112,56 124,62C112,64 90,64 76,64Z", "#b5d07f", .8)
        + stroke("M52,150L60,158L58,168", "#5b6572", 3) + stroke("M150,112L143,118L147,126", "#5b6572", 3)
        + oval(56, 116, 4, 3, "#c3ccd5", .7) + oval(143, 160, 5, 3.5, "#c3ccd5", .5),
        # Crystals.
        "earl": fill("M66,92L36,84L30,60L48,62Z", "#6fc3cf") + fill("M66,92L48,62L30,60Z", "#a6e4ea") + fill("M60,94L38,98L30,88L44,86Z", "#58aebb"),
        "earr": fill("M134,92L164,84L170,60L152,62Z", "#6fc3cf") + fill("M134,92L152,62L170,60Z", "#a6e4ea") + fill("M140,94L162,98L170,88L156,86Z", "#58aebb"),
        "arm": box(-9, -15, 18, 30, 7, "#75808d"), "foot": box(-15, -8, 30, 16, 6, "#5b6572"),
        "plate": plate("#eef1f0", "#e2a99a"),
    }


def gear(x, y, r, teeth, color, hub):
    points = []
    for i in range(teeth * 4):
        a = 2 * math.pi * i / (teeth * 4)
        reach = r if i % 4 in (0, 1) else r * .78
        points.append(f"{x + reach * math.cos(a):.2f},{y + reach * math.sin(a):.2f}")
    return fill("M" + "L".join(points) + "Z", color) + stroke("M" + "L".join(points) + "Z", color, 2) + oval(x, y, r * .36, r * .36, hub)


def coglet():
    rivets = "".join(oval(x, y, 2.8, 2.8, "#7d5b2c", .8) for x in (60, 140) for y in (92, 168))
    return {
        "bead": (100, 32), "mark": (134, 23), "head": (72, 70, -14), "ears": ((48, 100), (152, 100)),
        "shell": shade("a", "#e8c886", "#cfa65c", "#a67c3e")
        + stroke("M100,72V44", "#8d6b3a", 5) + box(86, 62, 28, 14, 5, "#8d6b3a")
        + box(46, 70, 108, 110, 32, "url(#a)") + box(46, 160, 108, 5, 2, "#8d6b3a", .55)
        + stroke("M62,86C68,80 76,78 84,78", "#ffffff", 5, .4) + rivets,
        "earl": gear(40, 100, 17, 8, "#8d9aa5", "#5d6872"), "earr": gear(160, 100, 17, 8, "#8d9aa5", "#5d6872"),
        "arm": box(-6, -15, 12, 17, 5.5, "#8d9aa5") + stroke("M-5.5,14C-9,6 -5,1 0,1C5,1 9,6 5.5,14", "#6b7782", 5),
        "foot": box(-15, -7, 30, 15, 6, "#6b7782"),
        "plate": box(56, 101, 88, 60, 20, "#8d6b3a", .55) + plate("#e9f6f4", "#8fd0c8"),
    }


SKINS = [("nib", "Nib", nib), ("morel", "Morel", morel), ("wick", "Wick", wick), ("pebble", "Pebble", pebble), ("coglet", "Coglet", coglet)]
# name, title, hue, least and most saturation
COLORS = [("own", "Original", None, 0, 0), ("moss", "Moss", .27, .3, .4), ("frost", "Frost", .56, .38, .55), ("plum", "Plum", .8, .28, .4)]


def recolor(shapes, hue, least, most):
    """The same picture in another hue: light stays light, dark stays dark."""
    def one(match):
        r, g, b = (int(match.group(1)[i:i + 2], 16) / 255 for i in (0, 2, 4))
        _, light, sat = colorsys.rgb_to_hls(r, g, b)
        if sat < .02 and light > .97:
            return match.group(0)  # shine stays white
        r, g, b = colorsys.hls_to_rgb(hue, light, max(least, min(sat, most)))
        return "#%02x%02x%02x" % tuple(round(v * 255) for v in (r, g, b))
    return re.sub(r"#([0-9a-f]{6})", one, shapes)


# ---------------------------------------------------------------- faces, hats and effects, shared by all

def eyes(wide):
    dy, out = (-1 if wide else 0), ""
    for x in (83, 117):
        out += oval(x, 123 + dy, 8.5 if wide else 7.5, 11 if wide else 9.5, DARK)
        out += oval(x + 2.6, 119 + dy, 2.9, 2.9, "#ffffff") + oval(x - 2.4, 127 + dy, 1.4, 1.4, "#ffffff", .75)
    return out


def cross(x, y, r=6):
    return stroke(f"M{x-r},{y-r}L{x+r},{y+r}M{x+r},{y-r}L{x-r},{y+r}", DARK, 4)


def heart(x, y, s, color):
    return fill(f"M{x},{y+s}C{x-1.7*s},{y-.1*s} {x-.9*s},{y-1.2*s} {x},{y-.35*s}C{x+.9*s},{y-1.2*s} {x+1.7*s},{y-.1*s} {x},{y+s}Z", color)


SHUT = stroke("M75,123Q83,130 91,123", DARK, 4) + stroke("M109,123Q117,130 125,123", DARK, 4)
SMILE = stroke("M75,125Q83,114 91,125", DARK, 4) + stroke("M109,125Q117,114 125,125", DARK, 4)
FACE = (52, 104, 96, 48)
FULL = (0, 0, 200, 200)
GOLD = "#f3b63f"

# name: (box on the canvas, picture width, picture height, drawing)
SHARED = {
    "shadow": ((40, 176, 120, 20), 128, 32, oval(100, 186, 52, 6, "#000000", .13)),
    "eyes": ((60, 104, 80, 40), 128, 64, eyes(False)),  # its middle, 100,124, is where a blink closes
    "facecalm": (FACE, 128, 64, stroke("M94,137Q100,142 106,137", DARK, 4)),
    "facehappy": (FACE, 128, 64, SMILE + fill("M90,134Q100,137 110,134Q109,149 100,149Q91,149 90,134Z", "#7c2f2a")
                  + fill("M94,145Q100,140 106,145Q103,149 100,149Q97,149 94,145Z", "#ef8f86")),
    "facewow": (FACE, 128, 64, eyes(True) + oval(100, 140, 5, 6, "#7c2f2a")),
    "facesleep": (FACE, 128, 64, SHUT + stroke("M97,139Q100,141 103,139", DARK, 4)),
    "faceyawn": (FACE, 128, 64, SHUT + oval(100, 141, 6.5, 7.5, "#7c2f2a") + oval(100, 145, 4, 2.6, "#ef8f86")),
    "facedead": (FACE, 128, 64, cross(83, 123) + cross(117, 123) + stroke("M94,142Q100,136 106,142", DARK, 4)),
    "facedizzy": (FACE, 128, 64, "".join(
        stroke(f"M{x},{123}a2.5,2.5 0 0 1 5,0a5,5 0 0 1 -10,0a7.5,7.5 0 0 1 15,0", DARK, 3) for x in (81, 115))
        + stroke("M92,140Q96,136 100,140T108,140", DARK, 4)),
    "stars": (FULL, 256, 256, star(26, 78, 11, GOLD) + star(176, 72, 9, "#43b581") + star(168, 38, 7, GOLD) + star(46, 42, 7, "#e98a68")),
    "star": ((-16, -16, 32, 32), 64, 64, star(0, 0, 13, GOLD)),
    "heart": ((-16, -16, 32, 32), 64, 64, heart(0, 0, 10, "#e8607a") + oval(-5, -4, 2.4, 1.8, "#ffffff", .7, -30)),
    "sparks": ((168, 60, 32, 32), 64, 64, stroke("M176,74L183,68", "#ffffff", 4) + stroke("M182,88L191,86", "#ffffff", 4)),
    "bigz": ((146, 34, 32, 32), 64, 64, stroke("M156,44h12l-12,13h12", "#8b9bab", 3.6)),
    "smallz": ((166, 12, 32, 32), 64, 64, stroke("M176,22h9l-9,10h9", "#8b9bab", 3.6)),
    # White, so the addon can give the bead any colour. Drawn around 0,0.
    "halo": ((-20, -20, 40, 40), 64, 64, oval(0, 0, 15, 15, "#ffffff")),
    "bead": ((-20, -20, 40, 40), 64, 64, oval(0, 0, 8.5, 8.5, "#ffffff")),
    "shine": ((-20, -20, 40, 40), 64, 64, oval(-2.5, -3, 2.6, 2.6, "#ffffff", .8)),
}

HEAD = (-36, -44, 72, 72)  # around the spot on the head where it sits, before it is tilted
MARK = (-16, -22, 32, 44)  # around the skin's "mark"
INK, BRASS, LEATHER = "#5a3208", "#c08a35", "#7a4a2b"


def marker(shapes):
    """A gold sign with a dark rim: the same lines three times, thinner and lighter."""
    return "".join(stroke(d, INK, w + 5) for d, w in shapes) + "".join(stroke(d, "#f7bd2c", w) for d, w in shapes) \
        + "".join(stroke(d, "#ffe58a", w * .3) for d, w in shapes)


def lens(x):
    return (f'<circle cx="{x}" cy="123" r="13.5" fill="#7fd6d0" fill-opacity=".24" stroke="#6e4714" stroke-width="7"/>'
            f'<circle cx="{x}" cy="123" r="13.5" fill="none" stroke="{BRASS}" stroke-width="4.4"/>'
            + stroke(f"M{x-11},117Q{x-8},111 {x-2},109.8", "#f2d08a", 1.8)
            + "".join(oval(x + 13.5 * math.cos(a), 123 + 13.5 * math.sin(a), 1.3, 1.3, "#6e4714") for a in (.8, 2.35, 3.93, 5.5)))


# More pictures that belong to an extra: behind the mascot, in its hood, or only shown now and then.
SHARED.update({
    "questdone": (MARK, 64, 64, marker([("M-7,-9C-7,-19 8,-19 8,-9C8,-2 0,-2 0,5", 6), ("M0,14.5V14.6", 7)])),
    # Around the lamp on the miner's helmet.
    "lampglow": ((-26, -38, 52, 52), 64, 64, '<defs><radialGradient id="g"><stop offset="0" stop-color="#fffbe0"/><stop offset=".25" '
                 'stop-color="#fff0a0" stop-opacity=".85"/><stop offset="1" stop-color="#ffdf6a" stop-opacity="0"/></radialGradient></defs>'
                 '<circle cx="0" cy="-12" r="25" fill="url(#g)"/>'),
    # The pack peeks out from behind, under the ear: a bedroll below it and a pickaxe on its side.
    "packback": ((124, 88, 76, 96), 128, 128, stroke("M172,158L184,104", "#8a5a34", 5)
                 + fill("M166,106Q182,90 199,111Q184,103 167,111Z", "#8f9aa6") + fill("M166,106Q182,90 199,111Q183,98 166,106Z", "#c3ccd5")
                 + box(120, 112, 56, 54, 13, LEATHER) + fill("M120,112H165Q177,114 176,128Q160,142 120,140Z", "#96603a")
                 + box(158, 134, 9, 13, 2.5, BRASS) + box(160.5, 137, 4, 6, 1, "#6e4714")
                 + box(120, 159, 62, 20, 10, "#4f7f86") + stroke("M150,160V178", "#d9c08c", 4)
                 + oval(180, 169, 8, 10, "#6fa3a8") + stroke("M180,169m0,-1a2.2,2.6 0 1 1 -2.4,2.8a4.8,6 0 1 1 6,3", "#355b61", 1.8)),
    "hoodshade": ((52, 96, 96, 72), 128, 64, oval(100, 132, 43, 31, "#1c1626", .54)),
    # In place of the eyes; its middle is where a blink closes, like theirs.
    "hoodeyes": ((60, 104, 80, 40), 128, 64, "".join(
        oval(x, 124, 11, 11, "#7df0c8", .16) + oval(x, 124, 8, 8, "#7df0c8", .3) + oval(x, 124, 4.8, 5.4, "#9dffdc")
        + oval(x, 123.4, 2.4, 2.8, "#f4fffb") for x in (83, 117))),
})

# name: (title, where, box, drawing). Where: on the head, on the face, on the body, a hood around the face, or over the head.
SHARED.update({
    "inkdrop": ((-16, -16, 32, 32), 32, 32, fill("M0,-12C8,-4 10,2 7,7C4,13 -5,13 -8,7C-11,1 -7,-5 0,-12Z", "#7b4d88") + oval(-2,-2,2,3,"#ffffff",.45)),
    "mossfleck": ((-16, -16, 32, 32), 32, 32, oval(-4,0,6,10,"#9dc35f",1,-30) + oval(4,1,5,8,"#638b48",1,35)),
    "flameglow": ((-20, -20, 40, 40), 64, 64, oval(0,0,17,17,"#ffb451",.18) + oval(0,0,10,10,"#ffd071",.35)),
})
HATS = {
    "travelpin": ("Explorer's star", "head", (-36, -44, 72, 72), star(0, -5, 19, "#7acdba") + oval(0,-5,5,5,"#fff3c4")),
    "championpin": ("Champion's pin", "head", (-36, -44, 72, 72), oval(0,-5,19,19,"#d59c43") + star(0,-5,14,"#fff1a3")),
    "quest": ("Quest marker", "over", MARK, marker([("M-1.5,-14.5H1.5L.4,3H-.4Z", 7.5), ("M0,14.5V14.6", 8)])),
    "fishing": ("Fishing hat", "head", HEAD, fill("M-18,1C-20,-15 -15,-25 -5,-25C0,-22 5,-27 10,-24C17,-20 20,-12 18,1Z", "#b5a36b")
                + fill("M-19,-7C-8,-2 8,-2 19,-7L18.5,1C8,5 -8,5 -18.5,1Z", "#6f7f4a")
                + stroke("M-9,-20C-11,-16 -12,-13 -12,-10", "#d3c48d", 3)
                + fill("M-33,9C-32,-1 -20,-3 -17,-2C-8,2 8,2 17,-2C22,-3 32,-1 34,7C30,15 24,8 16,10C8,12 4,8 -4,10C-12,12 -18,8 -23,12C-28,16 -33,14 -33,9Z", "#a08e58")
                + stroke("M-28,8C-24,3 -20,3 -16,4C-6,7 6,7 16,4", "#c9b97f", 2)
                + stroke("M2,-3Q12,-12 20,-6", "#fffaf0", 1.3) + stroke("M20,-7V-2", "#5a4638", 2.4)
                + oval(20, 3, 6.6, 6.6, "#fff6ea") + fill("M13.4,3A6.6,6.6 0 0 1 26.6,3Z", "#d8453f") + oval(18, 0, 1.8, 1.2, "#ffffff", .7)),
    "chef": ("Chef's hat", "head", HEAD, "".join(oval(x, y, r, r, "#d9cdbd") for x, y, r in ((-14, -18, 11.5), (0, -25, 13), (13, -17, 10.5)))
             + "".join(oval(x, y, r, r, "#fffdf8") for x, y, r in ((-13.5, -19, 10), (0, -26, 11.5), (12, -18, 9)))
             + fill("M-17,-14H17L16,-4H-16Z", "#fffdf8") + stroke("M-9,-17V-9M-3,-18V-9M11,-15V-9", "#d9cdbd", 2)
             # The ladle is tucked into the band, in front, so that it stays clear of the bead.
             + stroke("M1,0L8,-21", "#65717d", 3.6) + fill("M1,-28.5A8,8 0 0 0 16.2,-23.5Z", "#8b98a5") + oval(8.6, -26, 8, 2.7, "#65717d", 1, 18)
             + box(-18, -8, 36, 13, 3.5, "#d9cdbd") + box(-17, -7, 34, 10.5, 3, "#fffaf0")),
    "wizard": ("Wizard hat", "head", HEAD, fill("M-19,2C-12,-14 -6,-30 6,-42C5,-30 12,-14 19,2Z", "#4b55a8") + oval(0, 3, 30, 7, "#3c4590")
               + fill("M-17,-2C-6,3 8,3 17.5,-2L19,3C8,8 -8,8 -19,3Z", GOLD) + star(0, -14, 6, GOLD) + star(7, -26, 3.6, "#ffe49a")),
    "goggles": ("Engineer's goggles", "face", (56, 104, 88, 38), stroke("M58,121L68,122M142,121L132,122", "#5d3a22", 7)
                + stroke("M59,119.6L66,120.4M141,119.6L134,120.4", LEATHER, 2.4)
                + stroke("M97,121Q100,118 103,121", "#6e4714", 7) + stroke("M97,121Q100,118 103,121", BRASS, 3.8) + lens(83) + lens(117)),
    "miner": ("Miner's helmet", "head", HEAD, fill("M-24,2C-25,-18 -13,-28 0,-28C13,-28 25,-18 24,2Z", "#e2a92f")
              + fill("M-4,-28H4L5.5,2H-5.5Z", "#c2851d") + stroke("M-17,-9C-15,-16 -11,-20 -8,-21.5", "#f8dc8d", 3)
              + oval(0, 3, 30, 5.5, "#a96f14") + oval(0, 1.4, 28, 4, "#e2a92f")
              + oval(0, -12, 10, 10, "#4d5863") + oval(0, -12, 7, 7, "#cfd6cf") + oval(-2, -14.4, 2.2, 1.7, "#ffffff", .9)),
    # Its other half is packback: this is the strap in front.
    "backpack": ("Adventurer's backpack", "body", (40, 146, 120, 40), fill("M49,150C66,167 134,167 151,150L152,158C136,176 64,176 48,158Z", LEATHER)
                 + stroke("M53,157C70,171.5 130,171.5 147,157", "#d9b487", 1.4) + box(92, 160, 16, 14, 3, BRASS) + box(96, 164, 8, 6, 1.5, LEATHER)),
    "pirate": ("Pirate hat", "head", HEAD, fill("M-34,3C-31,-12 -20,-14 -14,-25C-7,-35 7,-35 14,-25C20,-14 31,-12 34,3C20,-3 10,9 0,9C-10,9 -20,-3 -34,3Z", "#2d3040")
               + stroke("M-33,2C-30,-12 -19,-14 -13,-24.5C-6,-34 6,-34 13,-24.5C19,-14 30,-12 33,2", GOLD, 2.6)
               + stroke("M-10,-15L10,-3M10,-15L-10,-3", "#f3ead9", 3) + oval(0, -11, 7.2, 6.6, "#fffaf0") + box(-4, -7, 8, 6, 2, "#fffaf0")
               + oval(-2.8, -10.6, 1.8, 2, "#2d3040") + oval(2.8, -10.6, 1.8, 2, "#2d3040")),
    # Drawn around the face. Its other halves are hoodshade and hoodeyes.
    "hood": ("Tattered hood", "hood", (40, 76, 120, 104), '<path fill-rule="evenodd" fill="#51476a" d="M94,80C124,82 150,100 154,132C155,142 154,150 153,161'
             'L144,155L141,170L132,163L126,176L115,167L104,177L93,168L80,177L73,165L62,171L58,156L47,161C45,148 45,140 46,130C50,102 72,84 94,80Z'
             'M100,105C76,105 61,116 61,133C61,149 77,160 100,160C123,160 139,149 139,133C139,116 124,105 100,105Z"/>'
             + stroke("M100,104C75,104 60,115.5 60,133C60,150 76,161 100,161C124,161 140,150 140,133C140,115.5 125,104 100,104Z", "#352d49", 3.4)
             + stroke("M58,108C67,96 79,89 91,87", "#7a6d98", 3.4) + stroke("M118,90L124,99M146,122L141,128", "#352d49", 2.4)
             + box(66, 92, 13, 11, 2, "#6b7f5c") + stroke("M66,95l-3,-1M66,100l-3,1M79,95l3,-1M79,100l3,1", "#c9bfa6", 1.5)),
    # Only for holidays.
    "winter": ("Winter hat", "head", HEAD, fill("M-20,0C-18,-22 0,-34 22,-26C30,-22 32,-14 29,-8C24,-16 19,-14 20,0Z", "#cf3f3f")
               + fill("M-8,-22C0,-29 10,-30 20,-26C10,-25 0,-24 -8,-22Z", "#e97b72") + box(-25, -4, 50, 11, 5.5, "#fff8f0") + oval(29, -5, 7, 7, "#fff8f0")),
    "witch": ("Witch hat", "head", HEAD, fill("M-18,2C-12,-12 -8,-28 -10,-40C2,-34 14,-14 18,2Z", "#4a3a5c") + oval(0, 3, 30, 7, "#3a2d4a")
              + fill("M-16,-3C-6,2 8,2 16,-3L18,3C8,8 -8,8 -18,3Z", "#e5812e") + box(-5, -3, 10, 9, 2, "#f3c04f") + box(-2.5, -.5, 5, 4, 1, "#e5812e")),
}


# ---------------------------------------------------------------- making the files

def render(area, w, h, shapes):
    x, y, bw, bh = area
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x} {y} {bw} {bh}" width="{w * 4}" height="{h * 4}" '
           f'preserveAspectRatio="none">{shapes}</svg>')
    big = np.asarray(Image.open(io.BytesIO(svg2png(bytestring=svg.encode()))).convert("RGBA"), dtype=float)
    # Average 4x4 blocks with the colour weighted by its opacity.
    a = big[..., 3:] / 255
    small = np.concatenate([big[..., :3] * a, a], axis=2).reshape(h, 4, w, 4, 4).mean(axis=(1, 3))
    alpha = small[..., 3:]
    rgb = np.divide(small[..., :3], alpha, out=np.zeros_like(small[..., :3]), where=alpha > 0)
    return bleed(rgb, alpha[..., 0]), alpha[..., 0]


def bleed(rgb, alpha):
    """Spread the edge colour into the clear pixels, or the game's scaling puts a dark rim around the mascot."""
    known = alpha > 0
    for _ in range(12):
        total, count = np.zeros_like(rgb), np.zeros(alpha.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            total += np.roll(rgb * known[..., None], (dy, dx), (0, 1))
            count += np.roll(known, (dy, dx), (0, 1))
        new = ~known & (count > 0)
        rgb[new] = total[new] / count[new][:, None]
        known |= new
    return rgb


def save(name, area, w, h, shapes):
    if ONLY and not name.startswith(ONLY):
        return
    rgb, alpha = render(area, w, h, shapes)
    pixels = np.dstack([rgb, alpha * 255]).round().clip(0, 255).astype(np.uint8)
    header = struct.pack("<3B5x4H2B", 0, 0, 2, 0, 0, w, h, 32, 0x28)  # 32 bits, uncompressed, top row first
    with open(os.path.join(ROOT, "media", name + ".tga"), "wb") as f:
        f.write(header + pixels[..., [2, 1, 0, 3]].tobytes())


def lua(values):
    return "{ " + ", ".join(str(round(v, 2)) for v in values) + " }"


def main():
    out = ["-- Written by tools/build_art.py. Boxes are { left, top, width, height } on a 200x200 canvas.",
           "local _, ns = ...", "", "ns.CANVAS = 200", "ns.SKINS = {"]
    for skin, title, make in SKINS:
        parts = make()
        left, right = parts["ears"]
        out.append(f'    {{ key = "{skin}", title = "{title}", bead = {lua(parts["bead"])}, head = {lua(parts["head"])}, mark = {lua(parts["mark"])}, '
                   f'earl = {lua(left)}, earr = {lua(right)} }},')
        for color, _, hue, least, most in COLORS:
            def c(shapes):
                return shapes if hue is None else recolor(shapes, hue, least, most)
            name = f"{skin}-{color}-"
            save(name + "shell", FULL, 256, 256, c(parts["shell"]) + parts["plate"])
            # Ears are centred on the point they turn around.
            save(name + "earl", (left[0] - 44, left[1] - 44, 88, 88), 128, 128, c(parts["earl"]))
            save(name + "earr", (right[0] - 44, right[1] - 44, 88, 88), 128, 128, c(parts["earr"]))
            save(name + "arm", (-20, -20, 40, 40), 64, 64, c(parts["arm"]))
            save(name + "foot", (-20, -10, 40, 20), 64, 32, c(parts["foot"]))
    out += ["}", "ns.COLORS = {"] + [f'    {{ key = "{k}", title = "{t}" }},' for k, t, *_ in COLORS] + ["}", "ns.ART = {"]
    for name, (area, w, h, shapes) in SHARED.items():
        save(name, area, w, h, shapes)
        out.append(f"    {name} = {lua(area)},")
    out += ["}", "ns.HATS = {"]
    for name, (title, where, area, shapes) in HATS.items():
        w, h = (128, 64) if where != "head" else (128, 128)
        save("hat-" + name, area, w, h, shapes)
        out.append(f'    {name} = {{ title = "{title}", where = "{where}", box = {lua(area)} }},')
    out += ["}", ""]
    with open(os.path.join(ROOT, "Art.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))

    # The speech bubble: a cream box with round corners, stretched by the game. 64 pixels, corners 12.
    save("bubble", (0, 0, 64, 64), 64, 64,
         '<rect x=".75" y=".75" width="62.5" height="62.5" rx="11" fill="#fffaf3" stroke="#d9c8b4" stroke-width="1.5"/>')
    # The icon in the addon list: Nib.
    n = nib()
    save("icon", (14, 6, 172, 184), 64, 64,
         oval(80, 179, 15, 8, "#a94d31") + oval(120, 179, 15, 8, "#a94d31") + n["earl"] + n["earr"] + n["shell"] + n["plate"] + eyes(False)
         + SHARED["facecalm"][3] + oval(52, 150, 9, 15, "#c4603f", 1, 24) + oval(148, 150, 9, 15, "#c4603f", 1, -24)
         + oval(129, 33, 15, 15, "#e9c9a4", .35) + oval(129, 33, 8.5, 8.5, "#e9c9a4") + oval(126.5, 30, 2.6, 2.6, "#ffffff", .8))


if __name__ == "__main__":
    main()
