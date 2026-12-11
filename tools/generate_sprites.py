#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Rev Garage — generator grafik pixel-art.

Uruchomienie (z katalogu głównego projektu):
    python3 tools/generate_sprites.py

Wymaga: Python 3.8+, Pillow i fontTools (pip install pillow fonttools).

Wszystkie grafiki są rysowane proceduralnie od zera (piksel po pikselu, wielokąty,
ręcznie zaprojektowane mapy pikseli). Marki, modele aut i napisy są fikcyjne.
Skrypt jest deterministyczny (stałe ziarno losowania), więc kolejne uruchomienia
dają identyczne pliki. Na końcu powstają arkusze podglądu docs/podglad_grafik.png
i docs/podglad_aut.png (auta w powiększeniu ×4).

Konwencje:
- 1 piksel grafiki = 1 piksel bazowej rozdzielczości gry (480x270).
- Elementy obracane w grze (koła, wskazówki) mają parzyste wymiary, żeby oś obrotu
  wypadała dokładnie na rogu piksela (brak "pływania" przy przyciąganiu do pikseli).
"""

import json
import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

import pixel_font as pf

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
DOCS = ROOT / "docs"
# Jersey 10 (OFL) służy tylko do wielkich liter logo i ikony; napisy w grze i na
# grafikach używają własnej czcionki Rev Pixel (tools/pixel_font.py).
FONT_LOGO = ROOT / "tools" / "fonts" / "Jersey10-Regular.ttf"

GENERATED = []  # (ścieżka względna, obraz) — do arkusza podglądu

# ---------------------------------------------------------------------------
# Paleta
# ---------------------------------------------------------------------------
T = (0, 0, 0, 0)
OUT = (12, 10, 18)          # gruby czarny obrys
WHITE = (255, 255, 255)
G0 = (26, 26, 32)
G1 = (42, 42, 52)
G2 = (62, 62, 74)
G3 = (86, 86, 102)
G4 = (116, 116, 134)
G5 = (170, 170, 188)
G6 = (220, 220, 232)
YELLOW = (255, 214, 64)
ORANGE = (255, 140, 32)
RED = (230, 40, 48)
CYAN = (64, 220, 255)
PINK = (255, 64, 170)
GREEN = (64, 230, 96)
SKIN = [(255, 206, 160), (230, 170, 120), (190, 130, 90), (140, 90, 60)]

# Lakiery: (najciemniejszy, ciemny, bazowy, jasny, odblask)
PAINTS = {
    "czerwony":  [(96, 10, 22), (156, 20, 32), (214, 38, 46), (246, 96, 84), (255, 182, 160)],
    "niebieski": [(14, 26, 84), (26, 56, 156), (44, 100, 224), (100, 156, 252), (186, 220, 255)],
    "bialy":     [(92, 98, 116), (152, 158, 176), (208, 212, 224), (238, 240, 246), (255, 255, 255)],
    "czarny":    [(10, 10, 16), (24, 24, 34), (46, 46, 60), (78, 78, 98), (140, 140, 170)],
    "zolty":     [(124, 82, 0), (204, 144, 10), (252, 204, 30), (255, 232, 96), (255, 250, 196)],
    "zielony":   [(10, 62, 32), (20, 122, 52), (42, 184, 74), (114, 228, 114), (204, 255, 194)],
}
PAINT_NAMES = {
    "czerwony": "Czerwony", "niebieski": "Niebieski", "bialy": "Biały",
    "czarny": "Czarny", "zolty": "Żółty", "zielony": "Zielony",
}

BAYER4 = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


# ---------------------------------------------------------------------------
# Narzędzia
# ---------------------------------------------------------------------------
def rgba(c, a=255):
    if len(c) == 4:
        return tuple(c)
    return (c[0], c[1], c[2], a)


def new(w, h, fill=T):
    return Image.new("RGBA", (w, h), rgba(fill) if fill != T else T)


def save(img, rel):
    path = ASSETS / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)
    GENERATED.append((rel, img))


def save_json(data, rel):
    path = ASSETS / rel
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def alpha_mask(img):
    return img.getchannel("A").point(lambda a: 255 if a > 0 else 0)


def shifted(mask, dx, dy):
    out = Image.new("L", mask.size, 0)
    out.paste(mask, (dx, dy))
    return out


def dilate(mask, diag=False):
    res = mask.copy()
    offs = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    if diag:
        offs += [(1, 1), (1, -1), (-1, 1), (-1, -1)]
    for dx, dy in offs:
        res = ImageChops.lighter(res, shifted(mask, dx, dy))
    return res


def outline(img, color=OUT, diag=False, thickness=1):
    """Dokłada obrys wokół nieprzezroczystych pikseli (na zewnątrz kształtu)."""
    for _ in range(thickness):
        m = alpha_mask(img)
        ring = ImageChops.subtract(dilate(m, diag), m)
        layer = Image.new("RGBA", img.size, rgba(color))
        base = Image.new("RGBA", img.size, T)
        base.paste(layer, (0, 0), ring)
        img = Image.alpha_composite(base, img)
    return img


def from_map(rows, pal):
    h = len(rows)
    w = max(len(r) for r in rows)
    img = new(w, h)
    px = img.load()
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            c = pal.get(ch)
            if c is not None:
                px[x, y] = rgba(c)
    return img


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def dither_pick(colors, t, x, y):
    """Gradient z ditheringiem Bayera: t w [0,1] -> kolor z listy."""
    t = max(0.0, min(1.0, t)) * (len(colors) - 1)
    i = int(t)
    if i >= len(colors) - 1:
        return colors[-1]
    f = t - i
    return colors[i + 1] if f * 16 > BAYER4[y % 4][x % 4] + 0.5 else colors[i]


def put(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), rgba(c))


def rect(img, x0, y0, x1, y1, c):
    """Prostokąt włącznie z krawędziami."""
    ImageDraw.Draw(img).rectangle([x0, y0, x1, y1], fill=rgba(c))


def hline(img, x0, x1, y, c):
    rect(img, x0, y, x1, y, c)


def vline(img, x, y0, y1, c):
    rect(img, x, y0, x, y1, c)


def ttf(size):
    return ImageFont.truetype(str(FONT_LOGO), size)


def text_mask(text, size):
    """Maska tekstu (bez wygładzania) przycięta do zawartości."""
    font = ttf(size)
    tmp = Image.new("L", (len(text) * size + 20, size * 2 + 10), 0)
    d = ImageDraw.Draw(tmp)
    d.fontmode = "1"
    d.text((8, 4), text, font=font, fill=255)
    bbox = tmp.getbbox()
    return tmp.crop(bbox) if bbox else tmp


def draw_text(img, x, y, text, size, color, center=False):
    m = text_mask(text, size)
    if center:
        x -= m.width // 2
    layer = Image.new("RGBA", m.size, rgba(color))
    img.paste(layer, (x, y), m)
    return m.size


# Mini czcionka 3x5 (cyfry i kilka liter) do tarcz zegarów.
TINY = {
    "0": ["111", "101", "101", "101", "111"],
    "1": ["010", "110", "010", "010", "111"],
    "2": ["111", "001", "111", "100", "111"],
    "3": ["111", "001", "011", "001", "111"],
    "4": ["101", "101", "111", "001", "001"],
    "5": ["111", "100", "111", "001", "111"],
    "6": ["111", "100", "111", "101", "111"],
    "7": ["111", "001", "010", "010", "010"],
    "8": ["111", "101", "111", "101", "111"],
    "9": ["111", "101", "111", "001", "111"],
    "K": ["101", "101", "110", "101", "101"],
    "M": ["10001", "11011", "10101", "10001", "10001"],
    "H": ["101", "101", "111", "101", "101"],
    "P": ["110", "101", "110", "100", "100"],
    "R": ["110", "101", "110", "101", "101"],
    "x": ["000", "101", "010", "101", "000"],
    "/": ["001", "001", "010", "100", "100"],
}


def tiny_width(text):
    return sum(len(TINY[ch][0]) for ch in text) + max(0, len(text) - 1)


def tiny_text(img, x, y, text, color, center=False):
    if center:
        x -= tiny_width(text) // 2
    for ch in text:
        glyph = TINY[ch]
        for gy, row in enumerate(glyph):
            for gx, bit in enumerate(row):
                if bit == "1":
                    put(img, x + gx, y + gy, color)
        x += len(glyph[0]) + 1


def circle_px(cx, cy, x, y):
    """Odległość środka piksela (x,y) od punktu (cx,cy) w układzie 'rogów pikseli'."""
    return math.hypot(x + 0.5 - cx, y + 0.5 - cy)


# ---------------------------------------------------------------------------
# UI: przyciski, panele, pasek górny
# ---------------------------------------------------------------------------
def make_block(fill, light, light2, dark, shadow=True, pressed=False, edge=OUT):
    """Ciemnoszary 'klocek' 18x18 z pikselowym cieniem 2 px (9-patch 20x20)."""
    img = new(20, 20)
    ox = oy = 2 if pressed else 0
    if shadow and not pressed:
        rect(img, 2, 2, 19, 19, (0, 0, 0, 150))
    x0, y0, x1, y1 = ox, oy, ox + 17, oy + 17
    rect(img, x0, y0, x1, y1, edge)
    rect(img, x0 + 1, y0 + 1, x1 - 1, y1 - 1, fill)
    if pressed:
        # Wciśnięty: odwrócona faza (ciemna góra), brak cienia.
        hline(img, x0 + 1, x1 - 1, y0 + 1, dark)
        vline(img, x0 + 1, y0 + 1, y1 - 1, dark)
        hline(img, x0 + 2, x1 - 1, y1 - 1, light2)
    else:
        hline(img, x0 + 1, x1 - 1, y0 + 1, light)
        vline(img, x0 + 1, y0 + 2, y1 - 2, light2)
        hline(img, x0 + 1, x1 - 1, y1 - 1, dark)
        hline(img, x0 + 1, x1 - 1, y1 - 2, dark)
        vline(img, x1 - 1, y0 + 2, y1 - 1, dark)
    # Zaokrąglone rogi (1 px); róg leżący na cieniu dostaje kolor cienia.
    for (cx, cy) in [(x0, y0), (x1, y0), (x0, y1), (x1, y1)]:
        under_shadow = shadow and not pressed and cx >= 2 and cy >= 2
        img.putpixel((cx, cy), (0, 0, 0, 150) if under_shadow else T)
    for (cx, cy, ix, iy) in [(x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)]:
        img.putpixel((cx + ix, cy + iy), rgba(edge))
    if shadow and not pressed:
        img.putpixel((19, 19), T)
    return img


def gen_ui():
    save(make_block(G2, G4, G3, G1), "ui/button_normal.png")
    save(make_block(G3, G5, G4, G2), "ui/button_hover.png")
    save(make_block(G1, G4, G3, G0, pressed=True), "ui/button_pressed.png")
    save(make_block((36, 36, 42), (52, 52, 60), (46, 46, 54), (28, 28, 34), edge=(20, 18, 26)),
         "ui/button_disabled.png")
    # Wyróżniony (np. "WYŚCIG"): ten sam klocek, ale z akcentem pomarańczowym u góry.
    acc = make_block(G2, ORANGE, G3, G1)
    hline(acc, 1, 16, 2, (200, 90, 20))
    save(acc, "ui/button_primary.png")
    accp = make_block(G1, G4, G3, G0, pressed=True)
    hline(accp, 3, 18, 4, (200, 90, 20))
    save(accp, "ui/button_primary_pressed.png")

    # Panel 16x16 (9-patch, marginesy 4).
    p = new(16, 16)
    rect(p, 0, 0, 15, 15, OUT)
    rect(p, 1, 1, 14, 14, (74, 70, 96))
    rect(p, 2, 2, 13, 13, (20, 18, 32, 236))
    hline(p, 2, 13, 2, (34, 30, 52, 236))
    for (cx, cy) in [(0, 0), (15, 0), (0, 15), (15, 15)]:
        p.putpixel((cx, cy), T)
    save(p, "ui/panel.png")

    # Żeton waluty (kapsuła) 12x12.
    c = new(12, 12)
    rect(c, 0, 1, 11, 10, OUT)
    rect(c, 1, 0, 10, 11, OUT)
    rect(c, 1, 1, 10, 10, (12, 12, 20, 230))
    hline(c, 2, 9, 1, (54, 54, 70))
    save(c, "ui/chip.png")

    # Tło paska górnego 16x30 (kafelek poziomy; pasek ma 30 px, TopBar.HEIGHT).
    tb = new(16, 30)
    rect(tb, 0, 0, 15, 27, (16, 14, 28, 235))
    hline(tb, 0, 15, 27, (70, 58, 104))
    hline(tb, 0, 15, 28, OUT)
    hline(tb, 0, 15, 29, (0, 0, 0, 90))
    save(tb, "ui/topbar_bg.png")


# ---------------------------------------------------------------------------
# Ikony przycisków i walut: 24x24 px (od poprawki czytelności na telefonie; wcześniej 12x12).
# Każda ikona jest rysowana jasnymi kolorami w polu do 20x20 px, a icon_finish() przycina ją,
# ustawia na środku i dokłada ciemny obrys 2 px. Dzięki temu ikona mocno odcina się od
# ciemnoszarego przycisku. Ciemne detale wewnątrz kształtu to "k" (kolor obrysu) albo "D".
ICON_SIZE = 24
IC = {
    ".": None, "k": OUT, "W": WHITE, "L": (222, 224, 238), "M": (174, 178, 200), "m": (126, 130, 152),
    "D": (58, 58, 74),
    "Y": (255, 222, 74), "y": (238, 168, 36), "d": (172, 106, 24),
    "R": (248, 74, 66), "r": (184, 36, 48), "P": (255, 156, 136),
    "H": (238, 252, 255), "C": (146, 230, 255), "c": (70, 180, 242), "e": (38, 106, 212),
    "G": (156, 244, 132), "g": (72, 198, 88), "s": (30, 128, 60),
    "O": (255, 190, 100), "o": (228, 134, 52), "n": (150, 80, 34),
}


def ic_rect(img, x0, y0, x1, y1, ch):
    rect(img, x0, y0, x1, y1, IC[ch])


def ic_put(img, x, y, ch):
    if IC[ch] is None:
        if 0 <= x < img.width and 0 <= y < img.height:
            img.putpixel((x, y), T)
    else:
        put(img, x, y, IC[ch])


def ic_map(rows):
    return from_map(rows, IC)


def ic_shape(test, w=20, h=20):
    """Wnętrze z funkcji test(x, y) -> znak palety IC albo None (piksel pusty)."""
    img = new(w, h)
    for y in range(h):
        for x in range(w):
            ch = test(x, y)
            if ch is not None:
                ic_put(img, x, y, ch)
    return img


def icon_finish(inner, size=ICON_SIZE, width=None):
    """Przycina wnętrze, ustawia je na środku pola (width albo size) x size i dokłada obrys 2 px
    (pierwszy pas z narożnikami, drugi bez: zewnętrzne rogi są lekko zaokrąglone)."""
    box = inner.getbbox()
    if box:
        inner = inner.crop(box)
    w = width or size
    img = new(w, size)
    img.alpha_composite(inner, ((w - inner.width) // 2, (size - inner.height) // 2))
    img = outline(img, OUT, diag=True)
    return outline(img, OUT, diag=False)


def seg_dist(px, py, ax, ay, bx, by):
    """Odległość punktu od odcinka i położenie rzutu (0 = początek, 1 = koniec)."""
    dx, dy = bx - ax, by - ay
    t = ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)
    tc = max(0.0, min(1.0, t))
    return math.hypot(px - (ax + tc * dx), py - (ay + tc * dy)), t


def icon_flag():
    """Flaga w szachownicę na drzewcu (WYŚCIG, DRAG)."""
    img = new(20, 20)
    ic_rect(img, 0, 0, 1, 19, "L")
    vline(img, 1, 1, 19, IC["M"])
    ic_rect(img, 0, 0, 1, 1, "Y")
    for bx in range(5):
        off = bx % 2                                   # lekkie falowanie
        for by in range(4):
            x0, y0 = 3 + bx * 3, 1 + off + by * 3
            ic_rect(img, x0, y0, x0 + 2, y0 + 2, "W" if (bx + by) % 2 == 0 else "D")
    return icon_finish(img)


def icon_garage():
    """Garaż: czerwony dach i jasna brama z listwami."""
    img = new(20, 20)
    for y in range(8):                                 # dach
        x0, x1 = 9 - y, 10 + y
        hline(img, x0, x1, y, IC["R"])
        put(img, x0, y, IC["P"])
    hline(img, 0, 19, 8, IC["r"])
    hline(img, 0, 19, 9, IC["r"])
    ic_rect(img, 2, 10, 17, 19, "M")                   # ściany
    ic_rect(img, 5, 12, 14, 19, "W")                   # brama
    for y in (14, 17):
        hline(img, 5, 14, y, IC["m"])
    vline(img, 2, 10, 19, IC["L"])
    return icon_finish(img)


def icon_car():
    """Auto z boku (SALON): czerwone nadwozie, jasne szyby, koła z jasną piastą."""
    img = new(20, 20)
    cabin = {3: (7, 13), 4: (6, 14), 5: (5, 15), 6: (4, 16), 7: (3, 17)}
    for y, (x0, x1) in cabin.items():
        hline(img, x0, x1, y, IC["R"])
        if y >= 4:                                     # szyby
            hline(img, x0 + 1, 9, y, IC["C"])
            hline(img, 11, x1 - 1, y, IC["C"])
    put(img, 7, 4, IC["H"])
    put(img, 12, 4, IC["H"])
    ic_rect(img, 0, 8, 19, 13, "R")                    # nadwozie
    hline(img, 1, 18, 8, IC["P"])
    ic_rect(img, 0, 12, 19, 13, "r")
    ic_put(img, 0, 8, ".")
    ic_rect(img, 18, 9, 19, 10, "Y")                   # reflektor
    ic_rect(img, 0, 9, 0, 10, "O")
    for cx in (4.5, 15.5):                             # koła
        disc(img, cx, 14.5, 3.4, IC["D"])
        disc(img, cx, 14.5, 1.6, IC["L"])
    return icon_finish(img)


def icon_wrench():
    """Klucz płaski (SKLEP CZĘŚCI, CZĘŚCI)."""
    ax, ay, bx, by = 4.0, 16.0, 15.5, 4.5
    ux, uy = (bx - ax), (by - ay)
    ln = math.hypot(ux, uy)
    ux, uy = ux / ln, uy / ln

    def test(x, y):
        px, py = x + 0.5, y + 0.5
        d, _ = seg_dist(px, py, ax, ay, bx, by)
        inside = d <= 1.9 or math.hypot(px - bx, py - by) <= 4.6 or math.hypot(px - ax, py - ay) <= 3.4
        if not inside:
            return None
        t = (px - bx) * ux + (py - by) * uy             # szczęki klucza
        perp = -(px - bx) * uy + (py - by) * ux
        if t > -1.2 and abs(perp) < 1.8:
            return None
        if math.hypot(px - ax, py - ay) <= 1.3:         # otwór w oczku
            return None
        side = -(px - ax) * uy + (py - ay) * ux
        return "M" if side > 1.0 else "W" if side < -0.8 else "L"
    return icon_finish(ic_shape(test))


def icon_gear(teeth=8, r_body=6.4, r_tooth=9.4, r_hole=2.6, w=20, light="L", dark="M", top="W"):
    cx = cy = w / 2

    def test(x, y):
        px, py = x + 0.5, y + 0.5
        r = math.hypot(px - cx, py - cy)
        if r <= r_hole:
            return None
        ang = (math.degrees(math.atan2(py - cy, px - cx)) + 360) % 360
        step = 360 / teeth
        tooth = abs((ang + step / 2) % step - step / 2) < step * 0.22
        if r <= r_body or (tooth and r <= r_tooth):
            if px + py < w * 0.8:
                return top
            return dark if px + py > w * 1.25 else light
        return None
    return ic_shape(test, w, w)


def icon_options():
    """Koło zębate (OPCJE)."""
    return icon_finish(icon_gear())


def icon_crate():
    """Drewniana skrzynka z zamkiem (waluta: skrzynki)."""
    img = new(20, 18)
    rows = ["O", "O", "o", "n", "o", "k", "O", "O", "o", "o", "n", "O", "O", "o", "n", "O", "o", "n"]
    for y, ch in enumerate(rows):
        hline(img, 0, 19, y, IC[ch])
    for x0 in (0, 18):                                 # okucia na rogach
        ic_rect(img, x0, 0, x0 + 1, 17, "L")
        vline(img, x0 + 1, 0, 17, IC["M"])
    ic_rect(img, 7, 4, 12, 10, "k")                    # zamek
    ic_rect(img, 8, 5, 11, 9, "Y")
    hline(img, 8, 11, 9, IC["y"])
    ic_rect(img, 9, 6, 10, 8, "k")
    return icon_finish(img)


def icon_diamond():
    """Diament (waluta: diamenty)."""
    def test(x, y):
        if y <= 4:                                     # korona
            x0, x1 = 4 - y, 15 + y
            if not x0 <= x <= x1:
                return None
            if y == 0:
                return "W" if x < 12 else "H"
            if y == 4:
                return "c"
            return "H" if x < 7 else "W" if x < 13 else "C"
        hw = 10 - (y - 5)                              # dolna część
        if hw < 1 or not 10 - hw <= x <= 9 + hw:
            return None
        bl = 4 + (y - 5) * 0.6
        br = 15 - (y - 5) * 0.6
        return "H" if x < bl else "C" if x <= br else "e" if x > br + 1 else "c"
    return icon_finish(ic_shape(test, 20, 15))


def icon_cash():
    """Plik banknotów (waluta: gotówka)."""
    img = new(20, 16)
    ic_rect(img, 4, 0, 19, 10, "g")                    # banknot z tyłu
    hline(img, 4, 19, 0, IC["G"])
    ic_rect(img, 0, 4, 16, 15, "k")                    # przerwa między banknotami
    ic_rect(img, 0, 5, 15, 15, "G")                    # banknot z przodu
    ic_rect(img, 1, 6, 14, 14, "g")
    hline(img, 1, 14, 6, IC["G"])
    disc(img, 8, 10.5, 3.3, IC["G"])                   # godło
    disc(img, 8, 10.5, 1.8, IC["s"])
    for (x, y) in [(2, 7), (13, 13), (2, 13), (13, 7)]:
        put(img, x, y, IC["s"])
    return icon_finish(img)


def icon_lock():
    """Kłódka (FABUŁA zablokowana)."""
    img = new(16, 20)
    for y in range(9):                                 # kabłąk
        for x in range(16):
            r = math.hypot(x + 0.5 - 8, y + 0.5 - 8)
            if 3.0 <= r <= 5.4:
                ic_put(img, x, y, "W" if x < 8 else "M")
    ic_rect(img, 2, 8, 5, 9, "W")
    ic_rect(img, 10, 8, 13, 9, "M")
    ic_rect(img, 0, 9, 15, 19, "Y")                    # korpus
    hline(img, 0, 15, 9, IC["W"])
    ic_rect(img, 0, 17, 15, 19, "y")
    hline(img, 0, 15, 19, IC["d"])
    ic_rect(img, 6, 12, 9, 14, "k")                    # dziurka od klucza
    ic_rect(img, 7, 15, 8, 16, "k")
    return icon_finish(img)


def icon_arrow_left():
    """Strzałka w lewo (WRÓĆ, MENU)."""
    def test(x, y):
        if y > 13:
            return None
        d = abs(y - 6.5)
        if x <= 7 and x >= d - 0.5:                    # grot
            return "W" if y < 7 else "L"
        if 7 <= x <= 19 and 4 <= y <= 9:               # trzon
            return "W" if y < 7 else "L"
        return None
    return icon_finish(ic_shape(test, 20, 14))


def icon_chevron(left):
    """Szewron (poprzednie / następne auto); węższy (16x24), żeby strzałki obok auta
    nie wchodziły na przyciski na wąskim ekranie."""
    def test(x, y):
        d = abs(y - 9.5)
        x0 = int(d * 0.62)
        xx = x if left else 10 - x
        if x0 <= xx <= x0 + 4:
            return "W" if y < 10 else "L"
        return None
    return icon_finish(ic_shape(test, 11, 20), width=16)


def icon_pause():
    """Pauza (przycisk w wyścigu; mniejsza, żeby zmieścić się w górnym pasie)."""
    img = new(14, 14)
    for x0 in (0, 8):
        ic_rect(img, x0, 0, x0 + 5, 13, "W")
        vline(img, x0 + 5, 0, 13, IC["L"])
    return icon_finish(img, 18)


def icon_help():
    """Znak zapytania (instrukcja przed startem wyścigu), tej samej wielkości co pauza."""
    img = new(10, 14)
    ic_rect(img, 2, 0, 7, 1, "W")
    ic_rect(img, 0, 2, 1, 3, "W")
    ic_rect(img, 8, 1, 9, 5, "W")
    ic_rect(img, 6, 5, 7, 7, "W")
    ic_rect(img, 4, 7, 5, 9, "W")
    ic_rect(img, 4, 12, 5, 13, "W")
    vline(img, 9, 2, 5, IC["L"])
    return icon_finish(img, 18)


def icon_street():
    """Sygnalizator (tryb ULICA)."""
    img = new(12, 20)
    ic_rect(img, 0, 0, 11, 17, "M")
    vline(img, 0, 0, 17, IC["L"])
    ic_rect(img, 5, 18, 6, 19, "m")
    for cy, c in [(3.5, "R"), (9.0, "Y"), (14.5, "G")]:
        disc(img, 6, cy, 3.0, IC["k"])
        disc(img, 6, cy, 2.0, IC[c])
        put(img, 5, int(cy) - 1, IC["W"])
    return icon_finish(img)


def icon_ad():
    """Ekran z przyciskiem odtwarzania (reklama)."""
    img = new(20, 16)
    ic_rect(img, 0, 0, 19, 13, "L")
    ic_rect(img, 2, 2, 17, 11, "e")
    hline(img, 2, 17, 2, IC["c"])
    for i in range(7):                                 # trójkąt odtwarzania
        vline(img, 8 + i, 3 + i // 2, 10 - i // 2, IC["W"])
    ic_rect(img, 6, 14, 13, 15, "M")
    return icon_finish(img)


def icon_story():
    """Otwarta książka (tryb FABUŁA)."""
    img = new(20, 16)
    ic_rect(img, 0, 1, 8, 13, "W")
    ic_rect(img, 11, 1, 19, 13, "W")
    hline(img, 0, 8, 0, IC["W"])
    hline(img, 11, 19, 0, IC["W"])
    for y in (4, 7, 10):
        hline(img, 2, 7, y, IC["m"])
        hline(img, 12, 17, y, IC["m"])
    ic_rect(img, 9, 1, 10, 14, "k")
    ic_rect(img, 0, 14, 19, 15, "R")
    return icon_finish(img)


def icon_dyno():
    """Wykres mocy na kratce (HAMOWNIA)."""
    img = new(20, 18)
    ic_rect(img, 0, 0, 19, 17, "W")
    for x in range(4, 20, 5):
        vline(img, x, 1, 16, IC["L"])
    for y in range(4, 18, 5):
        hline(img, 1, 18, y, IC["L"])
    pts_p = [(2, 14), (6, 12), (9, 8), (12, 5), (15, 3), (17, 3)]
    pts_m = [(2, 11), (6, 8), (9, 6), (12, 7), (15, 9), (17, 12)]
    for pts, c in [(pts_m, "e"), (pts_p, "R")]:
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(abs(x1 - x0), abs(y1 - y0))
            for i in range(n + 1):
                x = round(x0 + (x1 - x0) * i / n)
                y = round(y0 + (y1 - y0) * i / n)
                ic_rect(img, x, y, x, y + 1, c)
    return icon_finish(img)


BUTTON_ICONS = {
    "icon_crate": icon_crate, "icon_diamond": icon_diamond, "icon_cash": icon_cash,
    "icon_lock": icon_lock, "icon_flag": icon_flag, "icon_garage": icon_garage,
    "icon_dealer": icon_car, "icon_parts": icon_wrench, "icon_options": icon_options,
    "icon_pause": icon_pause, "icon_help": icon_help, "icon_back": icon_arrow_left,
    "icon_prev": lambda: icon_chevron(True), "icon_next": lambda: icon_chevron(False),
    "icon_street": icon_street, "icon_ad": icon_ad, "icon_story": icon_story, "icon_dyno": icon_dyno,
}

def gen_icons():
    for name, draw in BUTTON_ICONS.items():
        save(draw(), f"ui/{name}.png")

    # Próbka lakieru 24x24 (biała, w grze barwiona kolorem lakieru) i ramka wyboru 28x28.
    sw = new(24, 24)
    rect(sw, 0, 1, 23, 22, OUT)
    rect(sw, 1, 0, 22, 23, OUT)
    rect(sw, 1, 1, 22, 22, OUT)
    rect(sw, 2, 2, 21, 21, (236, 236, 236))
    hline(sw, 3, 20, 2, WHITE)
    vline(sw, 2, 3, 20, WHITE)
    hline(sw, 3, 21, 20, (190, 190, 190))
    hline(sw, 2, 21, 21, (150, 150, 150))
    vline(sw, 21, 3, 21, (170, 170, 170))
    rect(sw, 4, 4, 7, 5, WHITE)
    save(sw, "ui/swatch.png")
    sel = new(28, 28)
    rect(sel, 0, 1, 27, 26, OUT)
    rect(sel, 1, 0, 26, 27, OUT)
    rect(sel, 1, 1, 26, 26, YELLOW)
    rect(sel, 2, 2, 25, 25, (190, 130, 20))
    rect(sel, 3, 3, 24, 24, T)
    save(sel, "ui/swatch_selected.png")


# ---------------------------------------------------------------------------
# Części tuningowe: ikony 24x24 (wnętrze do 20x20 + obrys 2 px), kropki poziomu, hamownia
# ---------------------------------------------------------------------------
METAL = [(92, 96, 116), (150, 156, 176), (206, 210, 226), (246, 248, 255)]   # metal (hamownia)
PMETAL = [(104, 108, 130), (164, 170, 192), (214, 218, 234), (248, 250, 255)]  # jaśniejszy, do ikon części


def disc(img, cx, cy, r, c):
    """Wypełnione koło o środku w rogu piksela (cx, cy)."""
    for y in range(img.height):
        for x in range(img.width):
            if circle_px(cx, cy, x, y) <= r:
                put(img, x, y, c)


def ring(img, cx, cy, r0, r1, c):
    for y in range(img.height):
        for x in range(img.width):
            if r0 <= circle_px(cx, cy, x, y) <= r1:
                put(img, x, y, c)


def part_icon_turbo():
    img = new(20, 20)
    ic_rect(img, 10, 1, 17, 7, "M")                    # wylot sprężarki
    hline(img, 10, 17, 1, PMETAL[3])
    hline(img, 10, 17, 7, PMETAL[0])
    ic_rect(img, 17, 0, 19, 8, "L")                    # kołnierz
    vline(img, 19, 0, 8, PMETAL[1])
    disc(img, 9, 11, 8.4, PMETAL[1])                    # obudowa (ślimak)
    ring(img, 9, 11, 6.6, 8.4, PMETAL[2])
    for y in range(20):
        for x in range(20):
            if circle_px(9, 11, x, y) <= 8.4 and x + y < 14:
                put(img, x, y, PMETAL[3])
    disc(img, 9, 11, 4.6, IC["D"])                     # wirnik
    for a in range(0, 360, 60):
        for d in (1.6, 2.6, 3.6):
            x = 9 + d * math.cos(math.radians(a + d * 18))
            y = 11 + d * math.sin(math.radians(a + d * 18))
            put(img, int(x), int(y), PMETAL[2])
    disc(img, 9, 11, 1.4, PMETAL[3])                    # piasta
    return icon_finish(img)


def part_icon_injector():
    img = new(16, 20)
    ic_rect(img, 5, 0, 10, 2, "m")                     # złącze
    hline(img, 5, 10, 0, PMETAL[2])
    ic_rect(img, 3, 3, 12, 10, "L")                    # korpus
    vline(img, 3, 3, 10, PMETAL[3])
    vline(img, 12, 3, 10, PMETAL[1])
    ic_rect(img, 3, 6, 12, 7, "R")                     # pierścień
    hline(img, 3, 12, 6, IC["P"])
    ic_rect(img, 5, 11, 10, 13, "M")                   # szyjka
    ic_rect(img, 6, 14, 9, 15, "L")                    # dysza
    for (x, y) in [(6, 17), (9, 17), (4, 18), (7, 18), (8, 18), (11, 18), (2, 19), (5, 19), (10, 19), (13, 19)]:
        ic_put(img, x, y, "C")
    return icon_finish(img)


def part_icon_ecu():
    img = new(20, 20)
    for i in range(5, 16, 3):                          # nóżki
        ic_rect(img, i, 0, i + 1, 2, "L")
        ic_rect(img, i, 17, i + 1, 19, "L")
        ic_rect(img, 0, i, 2, i + 1, "L")
        ic_rect(img, 17, i, 19, i + 1, "L")
    ic_rect(img, 3, 3, 16, 16, "k")                    # układ
    ic_rect(img, 4, 4, 15, 15, "m")
    hline(img, 4, 15, 4, IC["M"])
    vline(img, 4, 4, 15, IC["M"])
    ic_rect(img, 7, 7, 12, 12, "D")
    ic_rect(img, 8, 8, 11, 11, "g")
    ic_rect(img, 8, 8, 9, 9, "G")
    put(img, 13, 13, IC["Y"])
    return icon_finish(img)


def part_icon_exhaust():
    img = new(20, 18)
    ic_rect(img, 0, 10, 12, 15, "M")                   # rura
    hline(img, 0, 12, 10, PMETAL[3])
    hline(img, 0, 12, 11, PMETAL[2])
    hline(img, 0, 12, 15, PMETAL[0])
    ic_rect(img, 13, 7, 19, 17, "L")                   # końcówka
    vline(img, 13, 7, 17, PMETAL[3])
    ic_rect(img, 16, 9, 19, 15, "D")
    vline(img, 15, 8, 16, PMETAL[1])
    for (cx, cy, r) in [(5, 5, 3.2), (11, 2.6, 2.4)]:   # dymek
        disc(img, cx, cy, r, IC["M"])
        disc(img, cx - 0.8, cy - 0.8, r * 0.55, IC["W"])
    return icon_finish(img)


def part_icon_tire():
    img = new(20, 20)
    disc(img, 10, 10, 9.6, (86, 86, 106))              # opona (jaśniejsza niż obrys)
    for a in range(0, 360, 30):                        # bieżnik
        x = 10 + 8.4 * math.cos(math.radians(a))
        y = 10 + 8.4 * math.sin(math.radians(a))
        ic_rect(img, int(x), int(y), int(x), int(y), "D")
    disc(img, 10, 10, 5.6, PMETAL[2])                   # felga
    ring(img, 10, 10, 4.4, 5.6, PMETAL[3])
    for (x, y) in [(7, 7), (12, 7), (7, 12), (12, 12)]:
        put(img, x, y, PMETAL[0])
    disc(img, 10, 10, 1.6, PMETAL[1])
    return icon_finish(img)


def part_icon_gearbox():
    """Dwa zazębione koła (skrzynia: przełożenia)."""
    img = new(20, 20)
    big = icon_gear(teeth=9, r_body=5.4, r_tooth=7.8, r_hole=2.0, w=16)
    small = icon_gear(teeth=7, r_body=3.0, r_tooth=4.8, r_hole=1.0, w=10, light="Y", dark="y", top="W")
    img.alpha_composite(big, (0, 4))
    img.alpha_composite(small, (10, 0))
    return icon_finish(img)


def part_icon_weight():
    img = new(20, 18)
    for y in range(5, 18):                             # odważnik (trapez)
        inset = (17 - y) // 3
        hline(img, 0 + inset, 13 - inset, y, IC["M"])
        put(img, 0 + inset, y, IC["L"])
        put(img, 13 - inset, y, IC["m"])
    hline(img, 3, 10, 5, IC["L"])
    ring(img, 7, 4, 1.6, 3.2, IC["M"])                 # uchwyt
    rect(img, 0, 5, 13, 5, IC["L"])
    for (x, y) in [(3, 9), (3, 10), (3, 11), (3, 12), (3, 13), (4, 11), (5, 10), (5, 12), (6, 9), (6, 13),
                   (8, 9), (9, 9), (10, 9), (8, 10), (8, 11), (8, 12), (8, 13), (9, 13), (10, 13), (10, 12),
                   (10, 11), (9, 11)]:
        put(img, x, y, IC["k"])                        # napis KG
    ic_rect(img, 16, 6, 17, 13, "g")                   # strzałka w dół
    for i in range(3):
        hline(img, 14 + i, 19 - i, 14 + i, IC["g"])
    vline(img, 16, 6, 13, IC["G"])
    return icon_finish(img)


def gen_parts():
    icons = {
        "turbo": part_icon_turbo(), "wtrysk": part_icon_injector(), "ecu": part_icon_ecu(),
        "wydech": part_icon_exhaust(), "opony": part_icon_tire(), "skrzynia": part_icon_gearbox(),
        "masa": part_icon_weight(),
    }
    for pid, img in icons.items():
        save(img, f"ui/parts/part_{pid}.png")
    # Kropki poziomu 6x6: zapalona, zgaszona, następny poziom (do kupienia).
    for name, (fill, hi) in {"on": (YELLOW, (255, 246, 190)), "off": (G1, G2),
                             "next": ((40, 120, 60), (64, 176, 80))}.items():
        pip = new(6, 6)
        rect(pip, 0, 0, 5, 5, OUT)
        rect(pip, 1, 1, 4, 4, fill)
        hline(pip, 1, 3, 1, hi)
        save(pip, f"ui/parts/pip_{name}.png")


# ---------------------------------------------------------------------------
# Hamownia: ściana warsztatu, podłoga, rolki, wentylator
# ---------------------------------------------------------------------------
def gen_dyno():
    # Ściana z blachy falistej (kafel 32x32, powtarzalny).
    wall = new(32, 32)
    for y in range(32):
        for x in range(32):
            k = (x % 8)
            c = [(30, 32, 44), (36, 38, 52), (42, 44, 60), (36, 38, 52), (30, 32, 44), (26, 28, 38),
                 (24, 26, 36), (26, 28, 38)][k]
            put(wall, x, y, c)
    hline(wall, 0, 31, 31, (20, 20, 28))
    for x in (3, 19):
        put(wall, x, 2, (60, 62, 80))
    save(wall, "sprites/dyno/wall.png")

    # Podłoga: beton z żółto-czarną krawędzią (kafel 32x24).
    floor = new(32, 24)
    rnd = random.Random(55)
    for y in range(24):
        for x in range(32):
            base = (58, 58, 66) if y > 3 else (34, 34, 40)
            if y > 3 and rnd.random() < 0.08:
                base = (66, 66, 76)
            put(floor, x, y, base)
    for x in range(32):
        stripe = ((x // 4) % 2 == 0)
        for y in (0, 1, 2):
            put(floor, x, y, YELLOW if stripe else (24, 22, 28))
    hline(floor, 0, 31, 3, OUT)
    save(floor, "sprites/dyno/floor.png")

    # Rolka hamowni (widać górną część walca w szczelinie podłogi): 2 klatki obrotu.
    for frame in range(2):
        rl = new(22, 8)
        rect(rl, 0, 0, 21, 7, OUT)
        rect(rl, 1, 1, 20, 6, (22, 20, 28))
        rect(rl, 3, 1, 18, 5, METAL[1])
        hline(rl, 3, 18, 1, METAL[3])
        hline(rl, 3, 18, 5, METAL[0])
        for x in range(3 + frame * 2, 19, 4):
            vline(rl, x, 2, 4, METAL[0])
        save(rl, f"sprites/dyno/roller_{frame}.png")

    # Wentylator chłodzący na stojaku (obudowa) i łopatki (osobno, do obracania).
    fan = new(36, 44)
    disc(fan, 18, 16, 15.5, G2)
    ring(fan, 18, 16, 13.5, 15.5, G4)
    disc(fan, 18, 16, 13.4, (18, 18, 24))
    rect(fan, 16, 31, 19, 39, G3)
    rect(fan, 8, 39, 27, 42, G2)
    hline(fan, 8, 27, 39, G4)
    fan = outline(fan)
    for a in range(0, 360, 30):                          # kratka
        for d in range(4, 14):
            x = 18 + d * math.cos(math.radians(a)) - 0.5
            y = 16 + d * math.sin(math.radians(a)) - 0.5
            if d % 3 == 0:
                put(fan, int(round(x)), int(round(y)), G3)
    save(fan, "sprites/dyno/fan.png")
    bl = new(24, 24)
    for k in range(3):
        a0 = k * 120
        for t in range(0, 50, 2):
            for d in range(3, 11):
                a = math.radians(a0 + t * (1.0 if d > 6 else 0.8))
                put(bl, int(12 + d * math.cos(a)), int(12 + d * math.sin(a)), G4 if d < 9 else G5)
    disc(bl, 12, 12, 2.6, G5)
    put(bl, 11, 11, WHITE)
    save(bl, "sprites/dyno/fan_blades.png")


# ---------------------------------------------------------------------------
# Logo "REV GARAGE"
# ---------------------------------------------------------------------------
def skew_mask(mask, step=3):
    w, h = mask.size
    sk = Image.new("L", (w + h // step + 1, h), 0)
    for y in range(h):
        row = mask.crop((0, y, w, y + 1))
        sk.paste(row, ((h - 1 - y) // step, y))
    return sk


def fill_bands(mask, bands):
    """Wypełnia maskę poziomymi pasami kolorów (bands: lista (do_ułamka_wysokości, kolor))."""
    w, h = mask.size
    img = new(w, h)
    px = img.load()
    mpx = mask.load()
    for y in range(h):
        f = (y + 0.5) / h
        col = bands[-1][1]
        for limit, c in bands:
            if f <= limit:
                col = c
                break
        for x in range(w):
            if mpx[x, y]:
                px[x, y] = rgba(col)
    return img


def gen_logo():
    fire = [(0.22, (255, 250, 190)), (0.40, (255, 220, 70)), (0.48, WHITE),
            (0.70, (255, 150, 36)), (1.0, (226, 62, 30))]
    chrome = [(0.22, WHITE), (0.42, (200, 214, 236)), (0.50, (96, 112, 150)),
              (0.70, (150, 168, 206)), (1.0, (230, 238, 255))]
    rev = skew_mask(text_mask("REV", 40))
    gar = skew_mask(text_mask("GARAGE", 40))
    rev_img = fill_bands(rev, fire)
    gar_img = fill_bands(gar, chrome)
    gap = 8
    pad = 8
    w = rev_img.width + gap + gar_img.width + pad * 2 + 22
    h = max(rev_img.height, gar_img.height) + pad * 2 + 16
    img = new(w, h)
    x0 = pad + 22
    y0 = pad
    img.alpha_composite(rev_img, (x0, y0))
    img.alpha_composite(gar_img, (x0 + rev_img.width + gap, y0))
    # Linie prędkości z lewej strony.
    th = rev_img.height
    for i, (yy, ln, c) in enumerate([(0.30, 18, YELLOW), (0.52, 26, ORANGE), (0.74, 14, RED)]):
        y = y0 + int(th * yy)
        rect(img, x0 - ln - 2, y, x0 - 4, y + 2, c)
    # Wewnętrzny ciemny obrys + gruby czarny obrys + cień.
    img = outline(img, (70, 16, 30))
    img = outline(img, OUT, thickness=2)
    shadow = new(img.width, img.height)
    sm = alpha_mask(img)
    shadow.paste(Image.new("RGBA", img.size, (54, 18, 84, 255)), (3, 3), sm)
    shadow.alpha_composite(img)
    img = shadow
    # Podtytuł na skośnej czarnej opasce.
    # Czcionka Rev Pixel: akcent nad Ś ma własny wiersz, więc napis jest czytelny.
    subtitle = "NOCNE WYŚCIGI DRAG"
    bw = pf.text_width(subtitle) + 16
    by = y0 + th + 5
    bx = img.width - bw - 6
    band = new(img.width, img.height + 4)
    d = ImageDraw.Draw(band)
    d.polygon([(bx + 4, by), (bx + bw + 4, by), (bx + bw + 1, by + 13), (bx - 3, by + 13)], fill=rgba(OUT))
    hline(band, bx + 4, bx + bw + 3, by, RED)
    pf.draw(band, bx + 8, by + 2, subtitle, WHITE)
    full = new(img.width, img.height + 4)
    full.alpha_composite(img)
    full.alpha_composite(band)
    img = full
    bbox = img.getbbox()
    img = img.crop((0, 0, bbox[2] + 1, bbox[3] + 1))
    save(img, "ui/logo.png")


# ---------------------------------------------------------------------------
# Auta (widok z boku, przodem w prawo)
# ---------------------------------------------------------------------------
CAR_W, CAR_H = 96, 32
GLASS = (36, 44, 70)
GLASS_HI = (108, 132, 176)
GLASS_HI2 = (70, 88, 128)
TRIM = (30, 30, 38)
TRIM2 = (52, 52, 64)
WELL = (22, 18, 28)
HEAD = (255, 250, 210)
HEAD2 = (200, 200, 170)
TAIL = (236, 34, 40)
TAIL2 = (255, 120, 104)
INDIC = (255, 156, 32)

CAR_MODELS = {
    # Nazwy aut są tylko w config/cars.json; tutaj id i rysunek nadwozia.
    "hayate_epr": {
        # Trzydrzwiowy hatchback: krótka maska przechodząca w długą, pochyloną szybę,
        # prawie pionowa klapa z małym spojlerem na dachu, wysokie pionowe lampy z tyłu.
        "wheel": "wheel_epr", "wheel_size": 12,
        "wheels": [(22, 26), (70, 26)],
        "body": [(11, 28), (10, 26), (10, 19), (11, 12), (12, 8), (14, 6), (40, 5), (45, 5), (47, 6),
                 (64, 14), (80, 17), (84, 18), (87, 21), (87, 27), (85, 28)],
        "extra": [[(8, 5), (16, 5), (16, 6), (9, 7)]],                            # spojler na dachu
        "glass": [[(18, 8), (28, 8), (28, 13), (16, 11)],
                  [(31, 8), (49, 8), (59, 13), (31, 13)]],
        "crease": 22, "sill": 27,
        "shoulder": (17, 11, 80),
        "details": [
            ("rect", 29, 8, 30, 13, TRIM),                                      # słupek B
            ("vline", 52, 9, 13, TRIM),                                         # trójkątna szybka
            ("rect", 10, 11, 11, 18, TAIL), ("px", 11, 11, TAIL2),              # pionowe lampy
            ("rect", 10, 24, 14, 28, TRIM),                                     # zderzak tylny
            ("rect", 77, 17, 83, 18, HEAD), ("px", 84, 19, HEAD2),              # lampa przednia
            ("px", 86, 21, INDIC),
            ("rect", 78, 24, 87, 25, TRIM),                                     # wlot w zderzaku
            ("vline", 30, 14, 26, "dark"), ("vline", 60, 14, 26, "dark"),        # długie drzwi
            ("hline", 33, 35, 16, TRIM),                                        # klamka
            ("rect", 56, 11, 58, 12, TRIM),                                     # lusterko
            ("rect", 8, 5, 16, 5, "light"), ("hline", 9, 16, 6, "dark"),
        ],
    },
    "kessler_k140": {
        # Pięciodrzwiowy hatchback z tylnym napędem: długa maska, kabina przesunięta do tyłu,
        # krótki zwis z przodu, mocno pochylona klapa, podwójny wydech.
        "wheel": "wheel_k140", "wheel_size": 14,
        "wheels": [(22, 25), (74, 25)],
        "body": [(5, 27), (4, 25), (4, 18), (5, 15), (9, 10), (14, 7), (18, 6), (30, 4), (38, 4),
                 (40, 5), (53, 12), (78, 14), (84, 15), (88, 17), (89, 20), (89, 26), (87, 27)],
        "extra": [[(10, 7), (18, 5), (18, 6), (11, 8)]],                          # lotka na klapie
        "glass": [[(16, 8), (27, 7), (27, 12), (12, 12)],
                  [(30, 7), (41, 7), (50, 12), (30, 12)]],
        "crease": 21, "sill": 26,
        "shoulder": (15, 6, 85),
        "details": [
            ("rect", 28, 7, 29, 12, TRIM),                                      # słupek B
            ("rect", 4, 15, 7, 16, TAIL), ("rect", 4, 17, 5, 17, TAIL), ("px", 7, 15, TAIL2),
            ("rect", 82, 16, 87, 16, HEAD), ("px", 88, 17, HEAD2),              # wąska lampa
            ("px", 89, 19, INDIC),
            ("rect", 82, 22, 88, 24, TRIM),                                     # duży wlot boczny
            ("rect", 83, 26, 88, 27, TRIM),
            ("vline", 29, 13, 25, "dark"), ("vline", 52, 13, 25, "dark"),        # drzwi przednie
            ("vline", 13, 13, 16, "dark"),                                      # tylne drzwi
            ("hline", 32, 34, 14, TRIM), ("hline", 16, 18, 14, TRIM),           # klamki
            ("rect", 48, 10, 50, 11, TRIM),                                     # lusterko
            ("rect", 4, 25, 8, 27, TRIM),                                       # dyfuzor
            ("hline", 5, 6, 26, (150, 150, 164)), ("hline", 8, 9, 26, (150, 150, 164)),  # końcówki wydechu
            ("hline", 11, 18, 6, "light"),
        ],
    },
    "falke_r9rs": {
        # Niskie coupé z silnikiem z tyłu: łuk dachu opadający aż do tyłu (fastback), błotniki
        # wyższe od maski z lampami na wierzchu, wielkie skrzydło na łabędzich szyjach.
        "wheel": "wheel_r9rs", "wheel_size": 14,
        "wheels": [(25, 25), (73, 25)],
        "body": [(5, 27), (4, 25), (4, 20), (5, 17), (10, 15), (20, 12), (30, 9), (38, 7), (46, 6),
                 (50, 7), (52, 8), (61, 13), (66, 13), (74, 12), (80, 11), (84, 12), (88, 15),
                 (92, 19), (93, 22), (93, 26), (92, 27)],
        "extra": [[(5, 3), (22, 2), (22, 4), (6, 5)],                             # skrzydło
                  [(4, 1), (6, 1), (6, 7), (4, 7)],                               # płyta boczna
                  [(17, 13), (18, 13), (16, 1), (14, 1), (14, 2), (15, 2)],       # łabędzia szyja
                  [(84, 26), (95, 26), (95, 27), (84, 27)]],                      # splitter
        "glass": [[(29, 13), (33, 11), (38, 9), (46, 8), (50, 9), (57, 13)]],
        "crease": 22, "sill": 26,
        "shoulder": (16, 6, 90),
        "details": [
            ("vline", 40, 9, 13, TRIM),                                         # szyba drzwi / boczna
            ("rect", 4, 18, 6, 19, TAIL), ("px", 6, 18, TAIL2),                 # listwa świateł
            ("hline", 9, 12, 16, TRIM), ("hline", 14, 17, 15, TRIM),            # żaluzje pokrywy
            ("poly", [(79, 12), (83, 12), (85, 14), (81, 14)], HEAD),           # lampa na błotniku
            ("px", 92, 20, INDIC),
            ("px", 67, 14, TRIM), ("px", 69, 14, TRIM), ("px", 71, 13, TRIM),     # żaluzje błotnika
            ("rect", 86, 22, 93, 24, TRIM),                                     # wlot w zderzaku
            ("vline", 40, 14, 25, "dark"), ("vline", 62, 14, 25, "dark"),        # drzwi
            ("hline", 44, 46, 15, TRIM),                                        # klamka
            ("rect", 57, 10, 59, 11, TRIM),                                     # lusterko
            ("rect", 4, 25, 10, 27, TRIM),                                      # dyfuzor
            ("hline", 6, 22, 3, "light"), ("hline", 6, 22, 4, "dark"),
            ("rect", 4, 1, 5, 7, "dark"),
            ("rect", 84, 26, 95, 27, TRIM),
        ],
    },
}


def car_mask(spec):
    m = Image.new("L", (CAR_W, CAR_H), 0)
    d = ImageDraw.Draw(m)
    d.polygon(spec["body"], fill=255)
    # Nadkola (cięcie kołem w układzie rogów pikseli).
    ws = spec["wheel_size"]
    arch_r = ws / 2 + 2
    px = m.load()
    for (cx, cy) in spec["wheels"]:
        for y in range(CAR_H):
            for x in range(CAR_W):
                if circle_px(cx, cy, x, y) <= arch_r:
                    px[x, y] = 0
    for poly in spec["extra"]:
        d.polygon(poly, fill=255)
    return m


def build_car(model_id, paint):
    spec = CAR_MODELS[model_id]
    dark2, dark, base, light, hi = paint
    tok = {"dark2": dark2, "dark": dark, "base": base, "light": light, "hi": hi}
    m = car_mask(spec)
    mp = m.load()
    img = new(CAR_W, CAR_H)
    px = img.load()
    crease, sill = spec["crease"], spec["sill"]
    sh_y, sh_x0, sh_x1 = spec["shoulder"]
    for y in range(CAR_H):
        for x in range(CAR_W):
            if not mp[x, y]:
                continue
            c = base
            if y >= sill:
                c = dark2
            elif y >= crease:
                c = dark
            elif y == crease - 1:
                c = dark if (x + y) % 2 == 0 else base  # przejście ditherem
            above = y > 0 and mp[x, y - 1]
            if not above:
                c = light
            elif y == sh_y and sh_x0 <= x <= sh_x1:
                c = light
            px[x, y] = rgba(c)
    # Szyby z odblaskiem.
    d = ImageDraw.Draw(img)
    for poly in spec["glass"]:
        d.polygon(poly, fill=rgba(GLASS))
    gm = Image.new("L", img.size, 0)
    gd = ImageDraw.Draw(gm)
    for poly in spec["glass"]:
        gd.polygon(poly, fill=255)
    gpx = gm.load()
    for y in range(CAR_H):
        for x in range(CAR_W):
            if gpx[x, y]:
                s = (x + y) % 16
                if s in (0, 1):
                    px[x, y] = rgba(GLASS_HI)
                elif s == 3:
                    px[x, y] = rgba(GLASS_HI2)
                if y > 0 and not gpx[x, y - 1]:
                    px[x, y] = rgba(TRIM)  # górna uszczelka
    # Detale.
    for det in spec["details"]:
        kind = det[0]
        col = det[-1]
        col = tok.get(col, col) if isinstance(col, str) else col
        if kind == "rect":
            rect(img, det[1], det[2], det[3], det[4], col)
        elif kind == "px":
            put(img, det[1], det[2], col)
        elif kind == "hline":
            hline(img, det[1], det[2], det[3], col)
        elif kind == "vline":
            vline(img, det[1], det[2], det[3], col)
        elif kind == "poly":
            ImageDraw.Draw(img).polygon(det[1], fill=rgba(col))
    # Przycięcie detali do sylwetki (żeby nie wystawały poza nadkola).
    clip = Image.new("RGBA", img.size, T)
    clip.paste(img, (0, 0), m)
    img = outline(clip, OUT)
    # Wnęki kół: ciemny pierścień między oponą a obrysem nadkola.
    px = img.load()
    ws = spec["wheel_size"]
    for (cx, cy) in spec["wheels"]:
        for y in range(CAR_H):
            for x in range(CAR_W):
                if y <= sill + 1 and px[x, y][3] == 0 and circle_px(cx, cy, x, y) <= ws / 2 + 1:
                    px[x, y] = rgba(WELL)
    return img


def build_wheel(size, style):
    """Koło o parzystym rozmiarze (oś obrotu na środku obrazka)."""
    img = new(size, size)
    px = img.load()
    c = size / 2
    r = size / 2
    rim_r = r - 2.6 if size >= 14 else r - 2.4
    styles = {
        # pięć szerokich ramion, srebrne
        "epr":   dict(spokes=5, sw=0.40, rim=(196, 200, 212), gap=(40, 40, 50), lip=(232, 234, 244), hub=(120, 124, 140)),
        # podwójne ramiona, ciemnoszare
        "k140":  dict(spokes=10, sw=0.42, rim=(118, 122, 136), gap=(30, 30, 38), lip=(176, 180, 194), hub=(80, 82, 96)),
        # centralna nakrętka (czerwona), dziesięć cienkich ramion, czarne
        "r9rs":  dict(spokes=10, sw=0.34, rim=(64, 66, 78), gap=(22, 22, 28), lip=(150, 154, 168), hub=(220, 44, 52)),
    }
    s = styles[style]
    for y in range(size):
        for x in range(size):
            d = circle_px(c, c, x, y)
            if d > r:
                continue
            if d > r - 1:
                col = OUT
            elif d > rim_r + 0.6:
                # Opona; odblask w lewym górnym ćwiartku.
                ang = math.atan2(y + 0.5 - c, x + 0.5 - c)
                col = (34, 34, 42)
                if -2.6 < ang < -1.6 and d > r - 2:
                    col = (62, 62, 74)
            elif d > rim_r - 0.4:
                col = s["lip"]
            elif d < 1.3:
                col = s["hub"]
            else:
                ang = math.atan2(y + 0.5 - c, x + 0.5 - c) % (2 * math.pi)
                seg = (2 * math.pi) / s["spokes"]
                frac = (ang % seg) / seg
                col = s["rim"] if frac < s["sw"] or frac > 1 - 0.05 else s["gap"]
            px[x, y] = rgba(col)
    return img


CAR_WHEELS = {"wheel_epr": (12, "epr"), "wheel_k140": (14, "k140"), "wheel_r9rs": (14, "r9rs")}


def gen_cars():
    meta = {"body_size": [CAR_W, CAR_H], "paints": {}, "models": {}}
    for pid, ramp in PAINTS.items():
        meta["paints"][pid] = {"name": PAINT_NAMES[pid], "color": "#%02x%02x%02x" % ramp[2]}
    for wid, (size, style) in CAR_WHEELS.items():
        save(build_wheel(size, style), f"sprites/cars/{wid}.png")
    for mid, spec in CAR_MODELS.items():
        for pid, ramp in PAINTS.items():
            save(build_car(mid, ramp), f"sprites/cars/{mid}_{pid}.png")
        meta["models"][mid] = {
            "wheel": spec["wheel"],
            "wheel_size": spec["wheel_size"],
            # Środki kół w pikselach tekstury nadwozia (róg piksela = oś obrotu).
            "wheels": [list(w) for w in spec["wheels"]],
        }
    # Cień pod autem.
    sh = new(CAR_W, 6)
    d = ImageDraw.Draw(sh)
    d.ellipse([4, 0, CAR_W - 5, 5], fill=(0, 0, 0, 120))
    d.ellipse([14, 1, CAR_W - 15, 4], fill=(0, 0, 0, 160))
    save(sh, "sprites/cars/car_shadow.png")
    save_json(meta, "sprites/cars/cars.json")
    # Grafiki aut, których już nie ma w CAR_MODELS (np. po wymianie modeli), są usuwane.
    made = {Path(rel).name for rel, _ in GENERATED if rel.startswith("sprites/cars/")}
    for f in sorted((ASSETS / "sprites" / "cars").glob("*.png")):
        if f.name not in made:
            f.unlink()
            imp = f.with_name(f.name + ".import")
            if imp.exists():
                imp.unlink()


# ---------------------------------------------------------------------------
# Tło: nocne miasto (warstwy paralaksy, kafelkowane poziomo co 480 px)
# ---------------------------------------------------------------------------
BG_W = 480


def gen_sky():
    rnd = random.Random(11)
    h = 270
    img = new(BG_W, h)
    px = img.load()
    cols = [(8, 8, 24), (12, 12, 34), (20, 16, 48), (34, 20, 66), (56, 26, 84), (88, 34, 98), (126, 48, 104)]
    for y in range(h):
        t = (y / (h - 1)) ** 1.15
        for x in range(BG_W):
            px[x, y] = rgba(dither_pick(cols, t, x, y))
    for _ in range(170):
        x = rnd.randrange(BG_W)
        y = int(rnd.random() ** 1.7 * 170)
        c = rnd.choice([(255, 255, 255), (190, 210, 255), (255, 232, 190), (150, 150, 200)])
        put(img, x, y, c)
    for _ in range(9):
        x, y = rnd.randrange(3, BG_W - 3), rnd.randrange(4, 90)
        put(img, x, y, WHITE)
        for dx, dy in [(1, 0), (-1, 0), (0, 1), (0, -1)]:
            put(img, x + dx, y + dy, (150, 160, 230))
    save(img, "sprites/bg/sky.png")

    moon = new(34, 34)
    mp = moon.load()
    for y in range(34):
        for x in range(34):
            d = circle_px(17, 17, x, y)
            if d <= 12:
                col = (250, 242, 206)
                if circle_px(21, 14, x, y) <= 11.5 and d > 0:
                    col = (250, 242, 206)
                if circle_px(12, 13, x, y) <= 2.5 or circle_px(20, 21, x, y) <= 3 or circle_px(22, 10, x, y) <= 1.6:
                    col = (226, 214, 170)
                if d > 10.5 and x + y > 36:
                    col = (220, 206, 164)
                mp[x, y] = rgba(col)
            elif d <= 14:
                mp[x, y] = (250, 242, 206, 46)
            elif d <= 16:
                mp[x, y] = (250, 242, 206, 18)
    save(moon, "sprites/bg/moon.png")


def buildings_row(rnd, h, hmin, hmax, wmin, wmax):
    """Lista budynków (x0, szerokość, wysokość) dokładnie wypełniająca BG_W."""
    out = []
    x = 0
    while x < BG_W:
        w = rnd.randint(wmin, wmax)
        if BG_W - (x + w) < wmin:
            w = BG_W - x
        out.append((x, w, rnd.randint(hmin, hmax)))
        x += w
    return out


def neon_text(img, x, y, text, col, vertical=False):
    """Napis neonowy (czcionka Rev Pixel): jasny rdzeń + przygaszona poświata 1 px.
    Pionowo litery są ułożone jedna pod drugą co 9 px (jak na azjatyckich szyldach)."""
    layer = new(img.width, img.height)
    if vertical:
        for i, ch in enumerate(text):
            pf.draw(layer, x + (5 - pf.text_width(ch)) // 2, y + i * 9, ch, WHITE)
    else:
        pf.draw(layer, x, y, text, WHITE, center=True)
    m = alpha_mask(layer)
    halo = ImageChops.subtract(dilate(m, diag=True), m)
    img.paste(Image.new("RGBA", img.size, rgba(lerp(col, OUT, 0.5))), (0, 0), halo)
    img.paste(Image.new("RGBA", img.size, rgba(lerp(col, WHITE, 0.45))), (0, 0), m)


NEON_VERTICAL = ["BAR", "HOTEL", "KLUB", "SUSHI", "NEON"]
NEON_BOARDS = ["RAMEN", "24H", "TAXI", "HOTEL", "SUSHI"]


def gen_city():
    # --- daleka warstwa ---
    rnd = random.Random(21)
    h = 120
    far = new(BG_W, h)
    col = (34, 24, 62)
    for (x0, w, bh) in buildings_row(rnd, h, 34, 108, 14, 40):
        top = h - bh
        rect(far, x0, top, x0 + w - 1, h - 1, col)
        if rnd.random() < 0.35:  # schodkowy dach
            rect(far, x0 + w // 4, top - 6, x0 + w - 1 - w // 4, top, col)
        if rnd.random() < 0.3:   # antena z lampką
            ax = x0 + w // 2
            vline(far, ax, top - 14, top, col)
            put(far, ax, top - 15, (255, 70, 70))
        for wy in range(top + 4, h - 2, 4):
            for wx in range(x0 + 2, x0 + w - 2, 3):
                r = rnd.random()
                if r < 0.18:
                    put(far, wx, wy, (66, 54, 108))
                elif r < 0.21:
                    put(far, wx, wy, (156, 116, 92))
    save(far, "sprites/bg/city_far.png")

    # --- środkowa warstwa (okna, neony) ---
    rnd = random.Random(33)
    h = 150
    mid = new(BG_W, h)
    body = (20, 16, 38)
    edge = (32, 26, 56)
    lit = [(255, 210, 112), (244, 156, 64), (150, 220, 255), (255, 238, 180)]
    rows = buildings_row(rnd, h, 50, 132, 26, 58)
    for (x0, w, bh) in rows:
        top = h - bh
        rect(mid, x0, top, x0 + w - 1, h - 1, body)
        vline(mid, x0, top, h - 1, edge)
        hline(mid, x0, x0 + w - 1, top, edge)
        # okna 2x2 w siatce 4x5
        floor_lit = rnd.random()
        for wy in range(top + 5, h - 4, 5):
            row_on = rnd.random() < 0.14
            for wx in range(x0 + 3, x0 + w - 3, 4):
                if row_on or rnd.random() < 0.22 + floor_lit * 0.18:
                    c = rnd.choice(lit) if not row_on else lit[0]
                    rect(mid, wx, wy, wx + 1, wy + 1, c)
                else:
                    rect(mid, wx, wy, wx + 1, wy + 1, (30, 26, 54))
        # dach: zbiornik na wodę / klimatyzator
        r = rnd.random()
        if r < 0.3 and w > 30:
            tx = x0 + rnd.randint(4, w - 16)
            rect(mid, tx, top - 9, tx + 9, top - 3, (36, 30, 62))
            vline(mid, tx + 1, top - 3, top, (36, 30, 62))
            vline(mid, tx + 8, top - 3, top, (36, 30, 62))
            hline(mid, tx, tx + 9, top - 9, (52, 44, 84))
        elif r < 0.55:
            tx = x0 + rnd.randint(2, max(2, w - 10))
            rect(mid, tx, top - 4, tx + 7, top - 1, (40, 34, 66))
    # neony pionowe i billboardy z czytelnymi krótkimi napisami
    n_vert = n_board = 0
    for i, (x0, w, bh) in enumerate(rows):
        top = h - bh
        word = NEON_VERTICAL[n_vert % len(NEON_VERTICAL)]
        nh = 9 * len(word) + 3
        if i % 2 == 0 and bh > nh + 16:
            n_vert += 1
            nc = rnd.choice([PINK, CYAN, (255, 120, 60), (180, 120, 255)])
            nx = x0 + w - 11 if rnd.random() < 0.5 else x0 + 2
            ny = top + 8
            rect(mid, nx, ny, nx + 8, ny + nh, OUT)
            ImageDraw.Draw(mid).rectangle([nx, ny, nx + 8, ny + nh], outline=rgba(nc))
            neon_text(mid, nx + 2, ny, word, nc, vertical=True)
        elif i % 3 == 1 and w >= 30:
            word = NEON_BOARDS[n_board % len(NEON_BOARDS)]
            n_board += 1
            bw = min(w - 4, pf.text_width(word) + 10)
            bx = x0 + (w - bw) // 2
            by = top - 16
            nc = rnd.choice([PINK, CYAN, YELLOW])
            vline(mid, bx + 4, by + 12, top, (40, 34, 66))
            vline(mid, bx + bw - 5, by + 12, top, (40, 34, 66))
            rect(mid, bx, by, bx + bw - 1, by + 11, OUT)
            ImageDraw.Draw(mid).rectangle([bx, by, bx + bw - 1, by + 11], outline=rgba(nc))
            neon_text(mid, bx + bw // 2, by - 1, word, nc)
    save(mid, "sprites/bg/city_mid.png")

    # --- bliska warstwa: niskie sklepy i latarnie ---
    rnd = random.Random(44)
    h = 84
    near = new(BG_W, h)
    body = (12, 10, 24)
    for (x0, w, bh) in buildings_row(rnd, h, 34, 64, 40, 80):
        top = h - bh
        rect(near, x0, top, x0 + w - 1, h - 1, body)
        hline(near, x0, x0 + w - 1, top, (26, 22, 44))
        # witryna lub roleta
        if rnd.random() < 0.6:
            sx0, sx1 = x0 + 4, x0 + w - 5
            sy0, sy1 = h - 20, h - 3
            glow = rnd.choice([(255, 214, 140), (170, 230, 255), (255, 170, 210)])
            rect(near, sx0, sy0, sx1, sy1, lerp(glow, body, 0.35))
            for gx in range(sx0, sx1 + 1, 2):
                vline(near, gx, sy0, sy1, lerp(glow, body, 0.5))
            hline(near, sx0, sx1, sy0 - 3, OUT)
            hline(near, sx0, sx1, sy0 - 4, rnd.choice([RED, (40, 140, 220), (40, 170, 90)]))
        else:
            sx0, sx1 = x0 + 5, x0 + w - 6
            for gy in range(h - 22, h - 2, 2):
                hline(near, sx0, sx1, gy, (40, 38, 54))
                hline(near, sx0, sx1, gy + 1, (28, 26, 40))
        # okna piętra
        for wx in range(x0 + 5, x0 + w - 6, 8):
            if top + 6 < h - 28 and rnd.random() < 0.6:
                c = rnd.choice([(255, 206, 110), (36, 30, 58), (36, 30, 58)])
                rect(near, wx, top + 6, wx + 3, top + 9, c)
    # automaty z napojami
    for vx in (70, 310):
        rect(near, vx, h - 20, vx + 9, h - 1, OUT)
        rect(near, vx + 1, h - 19, vx + 8, h - 2, (230, 240, 255))
        rect(near, vx + 2, h - 17, vx + 7, h - 10, (90, 170, 255))
        for i in range(3):
            hline(near, vx + 2, vx + 7, h - 15 + i * 2, (255, 90, 90))
    # latarnie z poświatą
    for lx in (40, 200, 360):
        vline(near, lx, 6, h - 1, (54, 52, 70))
        vline(near, lx + 1, 6, h - 1, (34, 32, 46))
        hline(near, lx, lx + 10, 6, (54, 52, 70))
        rect(near, lx + 8, 7, lx + 12, 8, (255, 236, 170))
        # miękka poświata wokół lampy (półprzezroczyste piksele)
        for gy in range(2, 16):
            for gx in range(lx + 2, lx + 19):
                dd = math.hypot(gx - (lx + 10), (gy - 8) * 1.3)
                pr = near.getpixel((gx, gy))
                if pr[3] == 0 and 2.5 < dd < 8 and (gx + gy) % 2 == 0:
                    near.putpixel((gx, gy), (255, 230, 150, int(70 - dd * 7)))
    save(near, "sprites/bg/city_near.png")

    # --- ulica: chodnik, krawężnik, asfalt ---
    rnd = random.Random(55)
    h = 56
    st = new(BG_W, h, (36, 34, 46))
    rect(st, 0, 0, BG_W - 1, 9, (72, 70, 88))
    hline(st, 0, BG_W - 1, 0, (100, 98, 120))
    for x in range(0, BG_W, 12):
        vline(st, x, 1, 9, (56, 54, 70))
    hline(st, 0, BG_W - 1, 10, (150, 148, 168))
    rect(st, 0, 11, BG_W - 1, 12, (98, 96, 116))
    hline(st, 0, BG_W - 1, 13, OUT)
    stp = st.load()
    for y in range(14, h):
        for x in range(BG_W):
            r = rnd.random()
            if r < 0.06:
                stp[x, y] = rgba((48, 46, 60))
            elif r < 0.09:
                stp[x, y] = rgba((26, 24, 34))
    for x in range(0, BG_W, 48):
        rect(st, x + 4, 40, x + 27, 41, (200, 200, 214))
    rect(st, 0, h - 3, BG_W - 1, h - 1, (26, 24, 34))
    save(st, "sprites/bg/street.png")


# ---------------------------------------------------------------------------
# Tor drag: trybuny, nawierzchnia, opony-bandy, linie, tablice
# ---------------------------------------------------------------------------
STANDS_H = 106                  # TrackView.STANDS_H
STANDS_TIERS = 8
ROAD_H = 60                     # TrackView.ROAD_H
FAR_GROUND = 28                 # TrackView.FAR_GROUND (ziemia pod kołami na pasie dalekim)
NEAR_GROUND = 54                # TrackView.NEAR_GROUND


def gen_track():
    # Trybuny 480x106: dach, 8 rzędów widzów, bandy reklamowe i barierka. Leżą na dole widoku
    # toru, więc na telefonie widać tylko barierkę i bandy, a wyżej rzędy (do 8) tylko na
    # wysokim ekranie (4:3, tablet).
    rnd = random.Random(66)
    h = STANDS_H
    ads_y = h - 20
    st = new(BG_W, h)
    rect(st, 0, 10, BG_W - 1, ads_y - 1, (24, 22, 34))
    shirt = [(220, 50, 50), (60, 110, 230), (240, 220, 80), (240, 240, 240), (60, 190, 100),
             (240, 140, 40), (170, 80, 220), (40, 40, 50)]
    for tier in range(STANDS_TIERS):
        ty = 13 + tier * 9
        rect(st, 0, ty + 6, BG_W - 1, ty + 8, (70, 70, 84))
        hline(st, 0, BG_W - 1, ty + 6, (110, 110, 128))
        rect(st, 0, ty + 4, BG_W - 1, ty + 5, (36, 46, 110))
        x = rnd.randint(0, 3)
        while x < BG_W - 3:
            if rnd.random() < 0.82:
                sc = rnd.choice(shirt)
                sk = rnd.choice(SKIN)
                rect(st, x, ty + 2, x + 2, ty + 5, sc)
                rect(st, x, ty, x + 1, ty + 1, sk)
                if rnd.random() < 0.12:
                    vline(st, x + 2, ty - 2, ty + 1, sk)
                if rnd.random() < 0.04:
                    fc = rnd.choice([RED, YELLOW, CYAN, WHITE])
                    vline(st, x + 3, ty - 5, ty + 1, (180, 180, 190))
                    rect(st, x + 4, ty - 5, x + 7, ty - 3, fc)
            x += rnd.randint(4, 5)
    # dach
    rect(st, 0, 0, BG_W - 1, 8, (34, 32, 46))
    hline(st, 0, BG_W - 1, 8, (64, 62, 82))
    hline(st, 0, BG_W - 1, 9, OUT)
    for x in range(12, BG_W, 48):
        rect(st, x, 6, x + 7, 8, (255, 250, 220))
        for gy in range(10, 20):
            for gx in range(x - (gy - 9), x + 8 + (gy - 9)):
                if 0 <= gx < BG_W and (gx + gy) % 3 == 0:
                    pr = st.getpixel((gx, gy))
                    st.putpixel((gx, gy), rgba(lerp(pr[:3], (255, 250, 220), 0.25)))
    for x in range(0, BG_W, 96):
        rect(st, x + 40, 9, x + 42, ads_y - 1, (54, 54, 66))
        vline(st, x + 40, 9, ads_y - 1, (80, 80, 96))
    # bandy reklamowe (fikcyjne)
    rect(st, 0, ads_y, BG_W - 1, ads_y + 11, OUT)
    ads = [("REV GARAGE", ORANGE, OUT), ("TURBO", (40, 90, 220), WHITE), ("NOCNA LIGA", PINK, OUT),
           ("OPONY", YELLOW, OUT), ("OLEJ", (40, 170, 90), WHITE), ("1/4 MILI", RED, WHITE)]
    for i, (txt, bg, fg) in enumerate(ads):
        x0 = i * 80
        rect(st, x0 + 1, ads_y + 1, x0 + 78, ads_y + 10, bg)
        hline(st, x0 + 1, x0 + 78, ads_y + 1, lerp(bg, WHITE, 0.35))
        pf.draw(st, x0 + 40, ads_y - 1, txt, fg, center=True)
    # barierka
    rect(st, 0, h - 8, BG_W - 1, h - 1, (20, 20, 28))
    hline(st, 0, BG_W - 1, h - 7, (170, 170, 186))
    hline(st, 0, BG_W - 1, h - 3, (130, 130, 146))
    for x in range(0, BG_W, 16):
        vline(st, x, h - 8, h - 1, (150, 150, 166))
    save(st, "sprites/track/stands.png")

    # Nawierzchnia 480x60: ściana, pas daleki (ziemia FAR_GROUND), linia środkowa,
    # pas bliski (ziemia NEAR_GROUND), krawężnik.
    rnd = random.Random(77)
    h = ROAD_H
    rd = new(BG_W, h, (48, 46, 58))
    rect(rd, 0, 0, BG_W - 1, 5, (132, 132, 146))
    hline(rd, 0, BG_W - 1, 0, (186, 186, 198))
    hline(rd, 0, BG_W - 1, 1, (160, 160, 174))
    for x in range(0, BG_W, 32):
        vline(rd, x, 2, 5, (104, 104, 118))
    for i, c in enumerate([RED, (40, 90, 220), YELLOW]):
        x0 = 20 + i * 160
        rect(rd, x0, 2, x0 + 40, 4, c)
        hline(rd, x0, x0 + 40, 2, lerp(c, WHITE, 0.4))
    rect(rd, 0, 6, BG_W - 1, 7, (24, 22, 30))
    rp = rd.load()
    for y in range(8, 55):
        for x in range(BG_W):
            r = rnd.random()
            if r < 0.07:
                rp[x, y] = rgba((60, 58, 72))
            elif r < 0.12:
                rp[x, y] = rgba((38, 36, 46))
    # ślady gumy na pasach, tuż nad ziemią pod kołami
    for lane_y in (FAR_GROUND - 5, NEAR_GROUND - 5):
        for y in range(lane_y - 3, lane_y + 4):
            for x in range(BG_W):
                if rnd.random() < 0.5 and abs(y - lane_y) < 2 or rnd.random() < 0.15:
                    rp[x, y] = rgba((36, 34, 44))
    rect(rd, 0, 30, BG_W - 1, 33, (40, 38, 50))
    for x in range(0, BG_W, 24):
        rect(rd, x, 31, x + 13, 32, (236, 236, 244))
    hline(rd, 0, BG_W - 1, 55, (220, 220, 232))
    rect(rd, 0, 56, BG_W - 1, 58, (96, 96, 110))
    for x in range(0, BG_W, 20):
        rect(rd, x, 56, x + 9, 58, (200, 40, 48))
    hline(rd, 0, BG_W - 1, 59, OUT)
    save(rd, "sprites/track/road.png")

    # Opony-bandy 48x24 (kafelek).
    bt = new(48, 24)
    paint = [OUT, (220, 220, 232), (34, 34, 42), (214, 42, 48)]

    def tire(img, cx, cy, ring):
        p = img.load()
        for y in range(24):
            for x in range(48):
                for ox in (0, -48, 48):
                    d = circle_px(cx + ox, cy, x, y)
                    if d <= 6:
                        if d > 5.1:
                            c = OUT
                        elif d > 4.0:
                            c = ring
                        elif d > 2.6:
                            c = (30, 30, 38) if (x + y) % 3 else (46, 46, 56)
                        elif d > 1.6:
                            c = OUT
                        else:
                            c = (10, 8, 14)
                        p[x, y] = rgba(c)
    for i, cx in enumerate((6, 18, 30, 42)):
        tire(bt, cx, 6, paint[1] if i % 2 == 0 else paint[3])
    for i, cx in enumerate((12, 24, 36, 48)):
        tire(bt, cx, 17, paint[2] if i % 2 == 0 else (60, 60, 70))
    save(bt, "sprites/track/barrier_tires.png")

    # Linia startu i mety (skośne, przez oba pasy: wys. 48 = asfalt y 8..55 nawierzchni).
    sl = new(16, 48)
    for y in range(48):
        x = (47 - y) // 6
        rect(sl, x, y, x + 3, y, (236, 236, 244))
    save(sl, "sprites/track/start_line.png")
    fl = new(20, 48)
    for y in range(48):
        x = (47 - y) // 6
        for k in range(8):
            c = OUT if ((k // 4) + (y // 4)) % 2 else (236, 236, 244)
            put(fl, x + k, y, c)
    save(fl, "sprites/track/finish_line.png")

    # Tablica "META" 36x15 na ścianie toru (szachownica, napis na ciemnym polu).
    sg = new(36, 15)
    rect(sg, 1, 1, 34, 13, OUT)
    for y in range(2, 13):
        for x in range(2, 34):
            put(sg, x, y, WHITE if ((x // 3) + (y // 3)) % 2 else (30, 30, 36))
    rect(sg, 5, 3, 30, 11, OUT)
    pf.draw(sg, 18, 1, "META", YELLOW, center=True)
    save(sg, "sprites/track/sign_meta.png")


def gen_fx():
    """Dym spod kół: pasek 4 klatek 16x16 (kłąb rośnie i rzednie)."""
    strip = new(64, 16)
    light = (238, 238, 246)
    mid = (196, 196, 210)
    dark = (150, 150, 168)
    for f, rad in enumerate((3.0, 4.6, 6.0, 7.2)):
        for y in range(16):
            for x in range(16):
                d = circle_px(8, 8, x, y)
                if d > rad:
                    continue
                # Rzednięcie w późniejszych klatkach: szachownica dziur.
                if f == 2 and x % 2 == 0 and y % 2 == 0:
                    continue
                if f == 3 and (x + y) % 2 == 0:
                    continue
                shade = (x - 8) + (y - 8)
                c = light if shade < -rad * 0.4 else (mid if shade < rad * 0.6 else dark)
                strip.putpixel((f * 16 + x, y), rgba(c, 235 - f * 25))
    save(strip, "sprites/fx/smoke.png")


def gen_track_signs():
    """Tablice odległości 100/200/300 m na ścianie toru (33x13)."""
    for dist in (100, 200, 300):
        img = new(33, 13)
        rect(img, 0, 0, 32, 12, OUT)
        rect(img, 1, 1, 31, 11, (236, 236, 244))
        hline(img, 1, 31, 1, WHITE)
        hline(img, 1, 31, 11, (176, 176, 190))
        pf.draw(img, 17, 0, f"{dist} M", (24, 22, 34), center=True)
        save(img, f"sprites/track/dist_{dist}.png")


# ---------------------------------------------------------------------------
# Choinka startowa (HUD) + lampki
# ---------------------------------------------------------------------------
TREE_W, TREE_H = 22, 56
TREE_LAYOUT = {
    # Kolumna lewa = gracz, prawa = rywal. Współrzędne lewego górnego rogu nakładki.
    "columns_x": [3, 13],
    "prestage_y": 3, "stage_y": 7,
    "amber_y": [11, 18, 25], "green_y": 32, "red_y": 39,
    "small_size": [6, 3], "big_size": [6, 6],
}


def lamp(size, col, on):
    w, h = size
    img = new(w, h)
    p = img.load()
    for y in range(h):
        for x in range(w):
            d = circle_px(w / 2, h / 2, x * 1.0, y * (w / h)) if h != w else circle_px(w / 2, h / 2, x, y)
            if h == w and d > w / 2:
                continue
            if on:
                c = lerp(col, WHITE, 0.55) if d < w / 4.5 else col
                if h == w and d > w / 2 - 1:
                    c = lerp(col, OUT, 0.35)
            else:
                c = lerp(col, OUT, 0.72)
                if h == w and d < 1.6:
                    c = lerp(col, OUT, 0.55)
            p[x, y] = rgba(c)
    return img


def gen_tree():
    t = new(TREE_W, TREE_H)
    rect(t, 9, 46, 12, TREE_H - 1, (90, 90, 104))
    vline(t, 9, 46, TREE_H - 1, (140, 140, 156))
    rect(t, 1, 1, TREE_W - 2, 46, (20, 20, 26))
    rect(t, 2, 2, TREE_W - 3, 45, (36, 36, 44))
    vline(t, 10, 2, 45, (20, 20, 26))
    vline(t, 11, 2, 45, (20, 20, 26))
    L = TREE_LAYOUT
    for cx in L["columns_x"]:
        for key, col in (("prestage_y", (255, 240, 170)), ("stage_y", (255, 240, 170))):
            t.alpha_composite(lamp(L["small_size"], col, False), (cx, L[key]))
        for ay in L["amber_y"]:
            t.alpha_composite(lamp(L["big_size"], (255, 170, 20), False), (cx, ay))
        t.alpha_composite(lamp(L["big_size"], (40, 240, 90), False), (cx, L["green_y"]))
        t.alpha_composite(lamp(L["big_size"], (250, 40, 40), False), (cx, L["red_y"]))
    t = outline(t)
    # obrys poszerza obraz? nie — rysunek zostawia 1 px marginesu
    save(t, "hud/tree.png")
    save(lamp(L["small_size"], (255, 240, 170), True), "hud/lamp_stage.png")
    save(lamp(L["big_size"], (255, 170, 20), True), "hud/lamp_amber.png")
    save(lamp(L["big_size"], (40, 240, 90), True), "hud/lamp_green.png")
    save(lamp(L["big_size"], (250, 40, 40), True), "hud/lamp_red.png")
    save_json(TREE_LAYOUT, "hud/tree.json")


# ---------------------------------------------------------------------------
# Deska rozdzielcza wyścigu (scripts/race/dashboard.gd): zegary, pedały, przyciski biegów,
# lewarek skrzyni, diody, doładowanie, tło; paski i stoper dla nakładki wyścigu.
#
# Deska ma DASH_H px (w pikselach sceny wyścigu, którą telefon powiększa 2×). Zegary mają skalę
# na górnym łuku (180°: zero z lewej, maksimum z prawej) i płaski dół: okienko wyświetlacza
# (bieg w obrotomierzu, prędkość w prędkościomierzu) leży pod osią wskazówki i sięga dolnej
# krawędzi tarczy, więc zegar jest niższy niż szeroki. Rozmiary, środki tarcz, okienka, osie
# wskazówek i kulisa lewarka trafiają do hud/dash.json, które czyta deska.
# ---------------------------------------------------------------------------
DASH_H = 54                     # Dashboard.HEIGHT
DIAL_FACE = (18, 16, 30)
DIAL_FACE_IN = (23, 21, 38)
DIAL_BEZEL = [(222, 226, 242), (156, 160, 184), (92, 94, 120), (62, 62, 84)]
DIAL_TEXT = (222, 226, 242)
DIAL_MINOR = (128, 128, 156)
DIAL_UNIT = (255, 150, 70)
LCD_BG = (14, 32, 28)
LCD_LINE = (18, 40, 34)
NEEDLE = (255, 92, 44)
NEEDLE_LIGHT = (255, 200, 150)
PEDAL_METAL = [(236, 238, 248), (196, 200, 216), (150, 154, 174), (108, 110, 132)]


def arc_angle(frac):
    """Skala zegarów deski: 0 -> 180° (lewo), 1 -> 0° (prawo), łukiem przez górę."""
    return math.pi * (1.0 - frac)


def dash_dial(w, h, bezel, ticks, labels, label_r, unit, lcd_size, end_dy=-10):
    """Tarcza zegara szerokości w (koło o promieniu w/2 i środku w (w/2, w/2)) przycięta
    płasko na wysokości h.

    ticks: [(ułamek skali, długość kreski)], labels: [(ułamek, napis)] na promieniu label_r
    (napisy na końcach skali leżą nad poziomą kreską, end_dy = górna krawędź komórki względem
    osi), unit: (napis jednostki, górna krawędź komórki napisu względem osi) albo None,
    lcd_size: (szer., wys.) okienka wyświetlacza na dole tarczy, pod osią.
    Zwraca (obraz, prostokąt wnętrza okienka [x, y, w, h], środek [x, y]).
    """
    img = new(w, h)
    p = img.load()
    c = w / 2
    R = w / 2
    for y in range(h):
        for x in range(w):
            d = circle_px(c, c, x, y)
            if d > R:
                continue
            edge = min(R - d, h - (y + 0.5))
            if edge < 1:
                col = OUT
            elif edge < bezel - 1:
                ang = math.atan2(y + 0.5 - c, x + 0.5 - c)
                t = (math.sin(ang + math.pi * 0.75) + 1) / 2
                col = dither_pick(DIAL_BEZEL, t, x, y)
            elif edge < bezel:
                col = OUT
            else:
                col = DIAL_FACE_IN if d < R - bezel - 6 else DIAL_FACE
            p[x, y] = rgba(col)
    d = ImageDraw.Draw(img)
    r_out = R - bezel - 1
    for frac, length in ticks:
        a = arc_angle(frac)
        r_in = r_out - length
        x0, y0 = c + math.cos(a) * r_in, c - math.sin(a) * r_in
        x1, y1 = c + math.cos(a) * r_out, c - math.sin(a) * r_out
        d.line([(x0 - 0.5, y0 - 0.5), (x1 - 0.5, y1 - 0.5)],
               fill=rgba(WHITE if length >= 3 else DIAL_MINOR))
    major_len = max(length for _, length in ticks)
    for frac, text in labels:
        tw = pf.text_width(text)
        if frac in (0, 1):
            edge = r_out - major_len - 1
            x0 = int(c - edge) if frac == 0 else int(c + edge) - tw
            pf.draw(img, x0, int(c) + end_dy, text, DIAL_TEXT)
            continue
        a = arc_angle(frac)
        lx = c + math.cos(a) * label_r
        ly = c - math.sin(a) * label_r
        pf.draw(img, int(round(lx - tw / 2)), int(round(ly)) - 6, text, DIAL_TEXT)
    if unit:
        pf.draw(img, int(c), int(c) + unit[1], unit[0], DIAL_UNIT, center=True)
    lw, lh = lcd_size
    lx0 = int(c) - lw // 2
    ly0 = h - lh
    rect(img, lx0, ly0, lx0 + lw - 1, h - 1, OUT)
    rect(img, lx0 + 1, ly0 + 1, lx0 + lw - 2, h - 3, LCD_BG)
    for yy in range(ly0 + 2, h - 2, 2):
        hline(img, lx0 + 1, lx0 + lw - 2, yy, LCD_LINE)
    hline(img, lx0 + 1, lx0 + lw - 2, h - 2, (70, 68, 96))
    return img, [lx0 + 1, ly0 + 1, lw - 2, lh - 3], [int(c), int(c)]


def dash_needle(length, tail):
    """Wskazówka 4 px szerokości; oś obrotu w punkcie (2, length) (róg piksela)."""
    n = new(4, length + tail + 1)
    rect(n, 1, 1, 2, length + tail - 1, NEEDLE)
    vline(n, 1, 1, length - 3, NEEDLE_LIGHT)
    rect(n, 1, length + 1, 2, length + tail - 1, (70, 66, 90))
    return outline(n)


def dash_hub(size=6):
    hub = new(size, size)
    r = size / 2
    for y in range(size):
        for x in range(size):
            dd = circle_px(r, r, x, y)
            if dd <= r:
                col = OUT if dd > r - 1 else ((178, 182, 204) if x + y < size - 1 else (96, 98, 122))
                if dd < 1.2:
                    col = NEEDLE
                put(hub, x, y, col)
    return hub


def scale_ticks(n_minor, major_every, major_len=4, minor_len=2):
    return [(i / n_minor, major_len if i % major_every == 0 else minor_len) for i in range(n_minor + 1)]


def dash_pedal(w, plate_h, arm_h, pressed, sink, slots="h"):
    """Metalowy pedał (pionowa płyta z otworami) na ramieniu u góry albo z zawiasem u dołu.

    Wciśnięty pedał „zapada się”: płyta jest o sink px niższa (odchylona od kierowcy),
    ciemniejsza, a jej górna krawędź leży niżej. Oba stany mają ten sam rozmiar obrazka.
    """
    H = arm_h + plate_h
    img = new(w, H)
    top = arm_h + (sink if pressed else 0)
    bottom = H - 1
    metal = PEDAL_METAL
    if pressed:
        metal = [lerp(m, (34, 32, 54), 0.45) for m in metal]
        # Cień w miejscu, z którego płyta zjechała (płyta „zapada się” w podłogę).
        rect(img, 1, arm_h, w - 2, top - 1, (0, 0, 0, 120))
    if arm_h:
        ax = w // 2
        rect(img, ax - 2, 0, ax + 1, top, OUT)
        vline(img, ax - 1, 0, top, (120, 122, 146) if not pressed else (88, 88, 110))
        vline(img, ax, 0, top, (70, 70, 92))
    ph = bottom - top + 1
    rect(img, 0, top, w - 1, bottom, OUT)
    for y in range(top + 1, bottom):
        t = (y - top) / max(1, ph - 1)
        for x in range(1, w - 1):
            put(img, x, y, dither_pick(metal, t * 0.85 + (0.12 if x > w * 0.7 else 0.0), x, y))
    hline(img, 1, w - 2, top + 1, metal[0] if not pressed else metal[1])
    vline(img, 1, top + 1, bottom - 1, metal[0] if not pressed else metal[1])
    hline(img, 1, w - 2, bottom - 1, metal[3])
    vline(img, w - 2, top + 2, bottom - 1, metal[3])
    if pressed:
        # Cień górnej krawędzi: płyta odchyla się od kierowcy.
        hline(img, 1, w - 2, top + 1, lerp(metal[3], OUT, 0.4))
    hole = (16, 14, 26) if not pressed else (10, 9, 18)
    lip = (78, 78, 100) if not pressed else (58, 58, 76)
    if slots == "h":
        n = max(3, (ph - 12) // 7)
        span = (ph - 10) / n
        for i in range(n):
            y0 = top + 6 + int(round(i * span))
            rect(img, 5, y0, w - 6, y0 + 2, hole)
            hline(img, 5, w - 6, y0 + 3, lip)
            put(img, 5, y0, metal[2])
            put(img, w - 6, y0, metal[2])
    else:
        rows = max(3, (ph - 10) // 8)
        span = (ph - 10) / rows
        for i in range(rows):
            y0 = top + 5 + int(round(i * span))
            for x0 in range(5, w - 8, 8):
                rect(img, x0 + 1, y0, x0 + 4, y0 + 4, hole)
                rect(img, x0, y0 + 1, x0 + 5, y0 + 3, hole)
                hline(img, x0 + 1, x0 + 4, y0 + 5, lip)
    for (bx, by) in ((3, top + 3), (w - 4, top + 3)):
        put(img, bx, by, metal[3])
    for (cx_, cy_) in ((0, top), (w - 1, top), (0, bottom), (w - 1, bottom)):
        img.putpixel((cx_, cy_), T)
    return img


SHIFT_W, SHIFT_H = 44, 28       # Dashboard.SHIFT_SIZE


def dash_shift_button(up, pressed):
    """Przycisk zmiany biegu: strzałka i podpis BIEG + / BIEG −; wciśnięty zjeżdża o 2 px."""
    W, H = SHIFT_W, SHIFT_H
    img = new(W, H)
    oy = 2 if pressed else 0
    if not pressed:
        rect(img, 2, 2, W - 1, H - 1, (0, 0, 0, 150))
    x0, y0, x1, y1 = 0, oy, W - 3, oy + H - 3
    if pressed:
        x0, x1 = 1, W - 2
    rect(img, x0, y0, x1, y1, OUT)
    fill = G1 if pressed else G2
    rect(img, x0 + 1, y0 + 1, x1 - 1, y1 - 1, fill)
    if pressed:
        hline(img, x0 + 1, x1 - 1, y0 + 1, G0)
        hline(img, x0 + 2, x1 - 2, y0 + 2, ORANGE)
    else:
        hline(img, x0 + 1, x1 - 1, y0 + 1, ORANGE if up else G4)
        if up:
            hline(img, x0 + 1, x1 - 1, y0 + 2, (200, 90, 20))
        vline(img, x0 + 1, y0 + 2, y1 - 2, G3)
        hline(img, x0 + 1, x1 - 1, y1 - 1, G1)
        vline(img, x1 - 1, y0 + 2, y1 - 1, G1)
    for (cx_, cy_) in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
        img.putpixel((cx_, cy_), T)
    for (cx_, cy_, ix, iy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
        img.putpixel((cx_ + ix, cy_ + iy), rgba(OUT))
    # Strzałka 12x6 z obrysem.
    cx = (x0 + x1 + 1) // 2
    arrow = new(W, H)
    col = YELLOW if pressed else WHITE
    for k in range(6):
        row = k if up else 5 - k
        half = k + 1
        hline(arrow, cx - half, cx + half - 1, oy + 4 + row, col)
    img.alpha_composite(outline(arrow))
    text = "BIEG +" if up else "BIEG −"
    pf.draw(img, cx, oy + 11, text, YELLOW if pressed else (236, 236, 246), center=True)
    return img


SHIFTER = {"pitch": 6, "x0": 4, "top": 10, "mid": 16, "bottom": 22, "knob": 6, "height": 32}


def dash_shifter_plate(gears):
    """Kulisa lewarka (widok z góry) dla 6–8 biegów: nieparzyste u góry, parzyste u dołu."""
    S = SHIFTER
    cols = (gears + 1) // 2
    W = 2 * S["x0"] + S["pitch"] * (cols - 1)
    H = S["height"]
    img = new(W, H)
    rect(img, 0, 0, W - 1, H - 1, OUT)
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            put(img, x, y, (58, 56, 78) if (y // 2) % 2 else (52, 50, 70))
    hline(img, 1, W - 2, 1, (98, 96, 124))
    vline(img, 1, 1, H - 2, (84, 82, 108))
    hline(img, 1, W - 2, H - 2, (34, 32, 48))
    vline(img, W - 2, 2, H - 2, (34, 32, 48))
    for (cx_, cy_) in ((0, 0), (W - 1, 0), (0, H - 1), (W - 1, H - 1)):
        img.putpixel((cx_, cy_), T)

    def groove(x0, y0, x1, y1):
        rect(img, x0, y0, x1, y1, (8, 8, 14))

    xs = [S["x0"] + S["pitch"] * i for i in range(cols)]
    groove(xs[0] - 2, S["mid"] - 2, xs[-1] + 1, S["mid"] + 1)
    for i, x in enumerate(xs):
        top_g = 2 * i + 1
        bot_g = 2 * i + 2
        y0 = S["top"] - 2 if top_g <= gears else S["mid"] - 2
        y1 = S["bottom"] + 1 if bot_g <= gears else S["mid"] + 1
        groove(x - 2, y0, x + 1, y1)
        if top_g <= gears:
            tiny_text(img, x, 2, str(top_g), (210, 210, 228), center=True)
        if bot_g <= gears:
            tiny_text(img, x, H - 7, str(bot_g), (210, 210, 228), center=True)
    # Dolna krawędź rowków jaśniejsza (wycięcie w płycie).
    px = img.load()
    for y in range(1, H - 1):
        for x in range(1, W - 1):
            if px[x, y][:3] == (8, 8, 14):
                if px[x, y + 1][:3] != (8, 8, 14) and px[x, y + 1][3]:
                    px[x, y + 1] = rgba((110, 108, 136))
    return img


def dash_knob(size=6):
    k = new(size, size)
    r = size / 2
    for y in range(size):
        for x in range(size):
            dd = circle_px(r, r, x, y)
            if dd <= r:
                if dd > r - 0.9:
                    col = OUT
                else:
                    t = ((x + 0.5) + (y + 0.5)) / size
                    col = dither_pick([(250, 250, 255), (196, 198, 214), (120, 122, 146), (76, 76, 98)], t * 0.9, x, y)
                put(k, x, y, col)
    put(k, 2, 2, WHITE)
    return k


def bar_frame(w, h=8):
    b = new(w, h)
    rect(b, 0, 0, w - 1, h - 1, OUT)
    rect(b, 1, 1, w - 2, h - 2, (60, 60, 74))
    rect(b, 2, 2, w - 3, h - 3, (16, 16, 24))
    return b


def bar_fill(cols, w, h=8):
    b = new(w, h)
    for x in range(2, w - 2):
        t = (x - 2) / max(1, w - 5)
        for y in range(2, h - 2):
            c = dither_pick(cols, t, x, y)
            if y == 2:
                c = lerp(c, WHITE, 0.35)
            if y == h - 3:
                c = lerp(c, OUT, 0.3)
            put(b, x, y, c)
    return b


TURBO_SEGMENTS = 9


def turbo_bar(lit):
    """Doładowanie: 9 segmentów (co 2/9 bar) w ramce 30x8; lit = zapalone (od niebieskich do
    czerwonych), inaczej ciemne."""
    W, H = 3 * TURBO_SEGMENTS + 3, 8
    b = new(W, H)
    rect(b, 0, 0, W - 1, H - 1, OUT)
    rect(b, 1, 1, W - 2, H - 2, (10, 9, 18))
    cols = [(70, 170, 255)] * 5 + [(255, 214, 64)] * 2 + [(255, 90, 50)] * 2
    for i in range(TURBO_SEGMENTS):
        x0 = 2 + 3 * i
        c = cols[i] if lit else lerp(cols[i], (10, 9, 18), 0.78)
        rect(b, x0, 2, x0 + 1, H - 3, c)
        if lit:
            put(b, x0, 2, lerp(c, WHITE, 0.5))
    return b


def gen_hud():
    layout = {"height": DASH_H}

    # Prędkościomierz 58x52: km/h do 300 albo mph do 200 (opisy na końcach skali, jednostka
    # u góry), prędkość w okienku na dole.
    sp_ticks_kmh = scale_ticks(12, 2, 3, 1)
    sp_ticks_mph = scale_ticks(8, 2, 3, 1)
    img, lcd, center = dash_dial(58, 52, 3, sp_ticks_kmh, [(0, "0"), (1, "300")],
                                 0, ("KM/H", -20), (38, 19), end_dy=-12)
    save(img, "hud/speedo_kmh.png")
    img, _, _ = dash_dial(58, 52, 3, sp_ticks_mph, [(0, "0"), (1, "200")],
                          0, ("MPH", -20), (38, 19), end_dy=-12)
    save(img, "hud/speedo_mph.png")
    layout["speedo"] = {"size": [58, 52], "center": center, "lcd": lcd, "needle_pivot": [2, 21],
                        "zone_radius": [0, 0]}

    # Obrotomierz 48x46: 0–10 tys. obr./min (opisy 2–8), czerwone pole i okno startu rysuje gra
    # w pierścieniu zone_radius (pod jasnymi kreskami), bieg w okienku na dole.
    img, lcd, center = dash_dial(48, 46, 3, scale_ticks(10, 2, 2, 1),
                                 [(i / 10, str(i)) for i in range(2, 9, 2)], 14, None, (18, 19))
    save(img, "hud/tacho.png")
    layout["tacho"] = {"size": [48, 46], "center": center, "lcd": lcd, "needle_pivot": [2, 16],
                       "zone_radius": [17.5, 20.5]}

    save(dash_needle(21, 3), "hud/needle_speedo.png")
    save(dash_needle(16, 3), "hud/needle_tacho.png")
    save(dash_hub(6), "hud/gauge_hub.png")

    # Doładowanie turbo: segmenty 0–2 bar (ramka zgaszona + zapalona do TextureProgressBar).
    save(turbo_bar(False), "hud/turbo_off.png")
    save(turbo_bar(True), "hud/turbo_on.png")
    layout["turbo"] = {"max_bar": 2.0, "segments": TURBO_SEGMENTS}

    # Diody zmiany biegu 5x5 na listwie 51x7 (8 diod co 6 px).
    for name, col in (("off", (46, 44, 64)), ("green", (60, 240, 90)), ("yellow", (255, 214, 64)),
                      ("red", (255, 56, 56))):
        led = new(5, 5)
        rect(led, 1, 0, 3, 4, OUT)
        rect(led, 0, 1, 4, 3, OUT)
        rect(led, 1, 1, 3, 3, col)
        if name != "off":
            put(led, 1, 1, lerp(col, WHITE, 0.6))
        save(led, f"hud/led_{name}.png")
    strip = new(51, 7)
    rect(strip, 0, 0, 50, 6, OUT)
    rect(strip, 1, 1, 49, 5, (10, 9, 18))
    for (cx_, cy_) in ((0, 0), (50, 0), (0, 6), (50, 6)):
        strip.putpixel((cx_, cy_), T)
    save(strip, "hud/led_strip.png")
    layout["leds"] = {"count": 8, "x0": 2, "y": 1, "pitch": 6}

    # Tło deski 480xDASH_H (kafelek): ciemny fiolet z drobną kratką, u góry linia jak w pasku górnym.
    db = new(BG_W, DASH_H)
    dp = db.load()
    for y in range(DASH_H):
        for x in range(BG_W):
            dp[x, y] = rgba((27, 25, 42) if ((x // 2) + (y // 2)) % 2 else (22, 20, 35))
    hline(db, 0, BG_W - 1, 0, OUT)
    hline(db, 0, BG_W - 1, 1, (70, 58, 104))
    hline(db, 0, BG_W - 1, 2, (40, 34, 62))
    save(db, "hud/dash_bg.png")

    # Pedały 40 px szerokości: sprzęgło i hamulec na ramieniu, gaz z zawiasem u dołu (otwory okrągłe).
    pedals = {"clutch": (40, 36, 4, 5, "h"), "brake": (40, 36, 4, 5, "h"), "gas": (40, 40, 0, 6, "o")}
    for name, (w, ph, arm, sink, slots) in pedals.items():
        save(dash_pedal(w, ph, arm, False, sink, slots), f"hud/pedal_{name}.png")
        save(dash_pedal(w, ph, arm, True, sink, slots), f"hud/pedal_{name}_down.png")
        # plate: płyta w obrazku [x, y, w, h] (pulsująca obwódka podpowiedzi ją otacza).
        layout[f"pedal_{name}"] = {"size": [w, ph + arm], "sink": sink, "plate": [0, arm, w, ph]}

    # Przyciski zmiany biegów.
    for up, nm in ((True, "up"), (False, "down")):
        save(dash_shift_button(up, False), f"hud/shift_{nm}.png")
        save(dash_shift_button(up, True), f"hud/shift_{nm}_down.png")
    layout["shift_button"] = [SHIFT_W, SHIFT_H]

    # Lewarek: kulisy dla 6, 7 i 8 biegów i gałka.
    for g in (6, 7, 8):
        save(dash_shifter_plate(g), f"hud/shifter_{g}.png")
    save(dash_knob(SHIFTER["knob"]), "hud/shifter_knob.png")
    layout["shifter"] = dict(SHIFTER)

    # Stoper nakładki wyścigu 72x16.
    lt = new(72, 16)
    rect(lt, 0, 0, 71, 15, OUT)
    rect(lt, 1, 1, 70, 14, (70, 70, 84))
    hline(lt, 1, 70, 1, (110, 110, 128))
    rect(lt, 3, 3, 68, 12, OUT)
    rect(lt, 4, 4, 67, 11, (22, 40, 34))
    for y in range(4, 12, 2):
        hline(lt, 4, 67, y, (26, 46, 38))
    for (cx_, cy_) in ((0, 0), (71, 0), (0, 15), (71, 15)):
        lt.putpixel((cx_, cy_), T)
    save(lt, "hud/lcd_timer.png")

    # Paski: postęp obu aut 40x8 i temperatura opon 80x8 (ramka + wypełnienie tego samego rozmiaru).
    save(bar_frame(40), "hud/bar_under.png")
    save(bar_fill([(40, 200, 90), (80, 240, 120)], 40), "hud/bar_fill_green.png")
    save(bar_fill([(200, 30, 40), (255, 80, 70)], 40), "hud/bar_fill_red.png")
    save(bar_frame(80), "hud/temp_under.png")
    save(bar_fill([(40, 90, 240), (40, 200, 240), (60, 230, 90), (250, 220, 50), (255, 120, 30), (240, 40, 40)], 80),
         "hud/bar_fill_temp.png")

    save_json(layout, "hud/dash.json")


# ---------------------------------------------------------------------------
# Ikona aplikacji: siatka s x s pikseli (48 dla icon.png, 64 i 60 dla iOS)
# ---------------------------------------------------------------------------
def app_icon_art(s, round_corners=True):
    """Ikona „R” na fioletowym tle z paskami prędkości; układ skaluje się z rozmiarem siatki.
    round_corners: przezroczyste rogi (iOS wymaga ikony bez przezroczystości, rogi zaokrągla sam)."""
    k = s / 48
    img = new(s, s)
    p = img.load()
    for y in range(s):
        for x in range(s):
            p[x, y] = rgba(dither_pick([(14, 12, 34), (40, 20, 70), (120, 44, 100)], y / (s - 1), x, y))
    if round_corners:
        for (cx, cy) in [(0, 0), (s - 1, 0), (0, s - 1), (s - 1, s - 1)]:
            p[cx, cy] = T
    for i, c in enumerate([YELLOW, ORANGE, RED]):
        y0 = round((30 + i * 4) * k)
        rect(img, round(3 * k), y0, round((14 - i * 3) * k), y0 + round(2 * k) - 1, c)
    m = skew_mask(text_mask("R", round(40 * k)))
    letter = fill_bands(m, [(0.25, (255, 250, 190)), (0.45, YELLOW), (0.52, WHITE), (0.75, ORANGE), (1.0, RED)])
    letter = outline(letter, OUT, thickness=2)
    canvas = new(s, s)
    canvas.alpha_composite(letter, ((s - letter.width) // 2 + round(3 * k), (s - letter.height) // 2))
    img.alpha_composite(canvas)
    return img


def gen_app_icon():
    img = app_icon_art(48)
    save(img, "ui/app_icon_48.png")
    big = img.resize((192, 192), Image.NEAREST)
    big.save(ROOT / "icon.png")
    # iOS (preset eksportu „iOS”): nieprzezroczysta ikona 1024 = siatka 64 x 16, z niej Godot
    # zmniejsza pozostałe rozmiary; ekran główny iPhone'a (180 i 120 px) dostaje ostrą siatkę 60
    # x 3 i x 2. Katalog platform/ ma .gdignore: pliki nie trafiają do gry, czyta je tylko eksport.
    ios = ROOT / "platform" / "ios"
    ios.mkdir(parents=True, exist_ok=True)
    app_icon_art(64, False).convert("RGB").resize((1024, 1024), Image.NEAREST).save(ios / "app_icon_1024.png")
    home = app_icon_art(60, False).convert("RGB")
    home.resize((180, 180), Image.NEAREST).save(ios / "app_icon_180.png")
    home.resize((120, 120), Image.NEAREST).save(ios / "app_icon_120.png")


# ---------------------------------------------------------------------------
# Arkusz podglądu
# ---------------------------------------------------------------------------
def gen_preview():
    scale = 2
    sheet_w = 1000
    x = y = 8
    row_h = 0
    placed = []
    for rel, img in GENERATED:
        if img.width > 200 and rel.startswith(("sprites/bg", "sprites/track", "hud/dash")):
            continue
        if rel.startswith("sprites/cars/") and not (rel.endswith("_czerwony.png") or "wheel" in rel
                                                    or "shadow" in rel or rel.startswith("sprites/cars/falke_r9rs")):
            continue
        w, h = img.width * scale, img.height * scale
        if x + w > sheet_w - 8:
            x = 8
            y += row_h + 8
            row_h = 0
        placed.append((x, y, img))
        x += w + 8
        row_h = max(row_h, h)
    wide = [img for rel, img in GENERATED if img.width > 200 and rel.startswith(("sprites/bg", "sprites/track"))]
    y += row_h + 12
    total_h = y + sum(i.height + 6 for i in wide) + 8
    sheet = Image.new("RGBA", (sheet_w, total_h), (40, 40, 52, 255))
    for (px_, py_, img) in placed:
        sheet.alpha_composite(img.resize((img.width * scale, img.height * scale), Image.NEAREST), (px_, py_))
    for img in wide:
        sheet.alpha_composite(img, (8, y))
        y += img.height + 6
    DOCS.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(DOCS / "podglad_grafik.png")


def gen_car_preview():
    """Podgląd aut w powiększeniu ×4 (docs/podglad_aut.png): wiersz na auto, trzy lakiery."""
    scale = 4
    paints = ["czerwony", "niebieski", "bialy"]
    gap = 6
    bg = (40, 40, 52, 255)
    sheet = Image.new("RGBA", (gap + (CAR_W + gap) * len(paints), gap + (CAR_H + 2 + gap) * len(CAR_MODELS)), bg)
    for row, (mid, spec) in enumerate(CAR_MODELS.items()):
        size, style = CAR_WHEELS[spec["wheel"]]
        wheel = build_wheel(size, style)
        for col, pid in enumerate(paints):
            car = new(CAR_W, CAR_H + 2)
            car.alpha_composite(build_car(mid, PAINTS[pid]), (0, 0))
            for (cx, cy) in spec["wheels"]:
                car.alpha_composite(wheel, (cx - size // 2, cy - size // 2))
            sheet.alpha_composite(car, (gap + col * (CAR_W + gap), gap + row * (CAR_H + 2 + gap)))
    DOCS.mkdir(parents=True, exist_ok=True)
    sheet = sheet.resize((sheet.width * scale, sheet.height * scale), Image.NEAREST)
    sheet.convert("RGB").save(DOCS / "podglad_aut.png")


def gen_font():
    """Czcionka Rev Pixel: plik TTF dla Godota + arkusz podglądu."""
    pf.build_ttf(ASSETS / "fonts" / "RevPixel-Regular.ttf")
    lines = ["ABCDEFGHIJKLMNOPQRSTUVWXYZ  0123456789", "ĄĆĘŁŃÓŚŹŻ  ąćęłńóśźż",
             "abcdefghijklmnopqrstuvwxyz  .,:;!?-+%/()$×→←↑↓◀▶•…°",
             "Zażółć gęślą jaźń. MENU GŁÓWNE • WYŚCIG • GARAŻ • SKLEP CZĘŚCI"]
    img = Image.new("RGBA", (360, 14 * len(lines) + 34), (24, 22, 36, 255))
    y = 2
    for line in lines:
        pf.draw(img, 4, y, line, (240, 240, 248))
        y += 14
    pf.draw(img, 4, y, "SKLEP CZĘŚCI  ŻÓŁĆ 24 px", YELLOW, scale=2)
    DOCS.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").resize((img.width * 2, img.height * 2), Image.NEAREST).save(DOCS / "podglad_czcionki.png")


def main():
    gen_font()
    gen_ui()
    gen_icons()
    gen_parts()
    gen_logo()
    gen_cars()
    gen_sky()
    gen_city()
    gen_track()
    gen_track_signs()
    gen_dyno()
    gen_fx()
    gen_tree()
    gen_hud()
    gen_app_icon()
    gen_preview()
    gen_car_preview()
    print(f"Wygenerowano {len(GENERATED)} grafik w {ASSETS}")


if __name__ == "__main__":
    main()
