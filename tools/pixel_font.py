# -*- coding: utf-8 -*-
"""
Rev Pixel — pikselowa czcionka gry Rev Garage (z pełnymi polskimi znakami).

Każdy znak to bitmapa w komórce 12 wierszy:
    wiersze 0-2   strefa akcentów nad wielkimi literami (kreska, kropka),
    wiersze 3-9   wielkie litery i cyfry (7 px wysokości),
    wiersze 5-9   małe litery (wysokość x = 5 px), akcenty małych liter w wierszach 2-3,
    wiersze 10-11 zejścia: ogonki ą ę Ą Ę oraz g j p q y.
Linia bazowa leży pod wierszem 9. Między literami 1 px odstępu.

Z bitmap budujemy plik TTF (każdy piksel to kwadrat w konturze), który w Godocie
renderuje się idealnie ostro przy rozmiarze 12 (1 px = 1 px) i jego wielokrotnościach
(24 = 2x, 36 = 3x). Ten sam zestaw bitmap rysuje napisy na grafikach (draw()).

Czcionka jest częścią projektu Rev Garage i jest udostępniana na licencji
SIL Open Font License 1.1 (assets/fonts/OFL-RevPixel.txt).
"""

CELL_H = 12
BASELINE = 10          # liczba wierszy nad linią bazową
CAP_TOP = 3
X_TOP = 5
SPACING = 1
SPACE_WIDTH = 3

# --- Wielkie litery i cyfry: 7 wierszy (3-9) -----------------------------------
CAPS = {
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
    "C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
    "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
    "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
    "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
    "G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"],
    "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "I": ["###", ".#.", ".#.", ".#.", ".#.", ".#.", "###"],
    "J": ["....#", "....#", "....#", "....#", "#...#", "#...#", ".###."],
    "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
    "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
    "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
    "N": ["#...#", "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#"],
    "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
    "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
    "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
    "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
    "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
    "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
    "W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."],
    "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
    "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
    "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
    "Ł": [".#...", ".#...", ".#.#.", ".##..", "##...", ".#...", ".####"],
    "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
    "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
    "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
    "3": ["#####", "...#.", "..#..", "...#.", "....#", "#...#", ".###."],
    "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
    "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
    "6": ["..##.", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
    "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
    "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
    "9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", ".##.."],
    "?": [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
    "/": ["....#", "....#", "...#.", "..#..", ".#...", "#....", "#...."],
    "\\": ["#....", "#....", ".#...", "..#..", "...#.", "....#", "....#"],
    "%": ["##..#", "##.#.", "...#.", "..#..", ".#...", ".#.##", "#..##"],
    "(": [".#", "#.", "#.", "#.", "#.", "#.", ".#"],
    ")": ["#.", ".#", ".#", ".#", ".#", ".#", "#."],
    "[": ["##", "#.", "#.", "#.", "#.", "#.", "##"],
    "]": ["##", ".#", ".#", ".#", ".#", ".#", "##"],
    "$": ["..#..", ".####", "#.#..", ".###.", "..#.#", "####.", "..#.."],
    "#": [".#.#.", "#####", ".#.#.", ".#.#.", ".#.#.", "#####", ".#.#."],
    "&": [".##..", "#..#.", "#.#..", ".#...", "#.#.#", "#..#.", ".##.#"],
    "@": [".###.", "#...#", "#.###", "#.#.#", "#.###", "#....", ".###."],
    "!": ["#", "#", "#", "#", "#", ".", "#"],
    "*": [".....", "#.#.#", ".###.", "#####", ".###.", "#.#.#", "....."],
    "<": ["....", "...#", "..#.", ".#..", "..#.", "...#", "...."],
    ">": ["....", "#...", ".#..", "..#.", ".#..", "#...", "...."],
    "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
    "×": [".....", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "....."],
    "=": ["....", "....", "####", "....", "####", "....", "...."],
    "-": ["...", "...", "...", "###", "...", "...", "..."],
    "–": [".....", ".....", ".....", "#####", ".....", ".....", "....."],
    "−": [".....", ".....", ".....", "#####", ".....", ".....", "....."],  # minus (jak „+”)
    "±": ["..#..", "..#..", "#####", "..#..", "..#..", ".....", "#####"],
    "—": [".......", ".......", ".......", "#######", ".......", ".......", "......."],
    "→": [".......", "....#..", ".....#.", "#######", ".....#.", "....#..", "......."],
    "←": [".......", "..#....", ".#.....", "#######", ".#.....", "..#....", "......."],
    "↑": ["..#..", ".###.", "#.#.#", "..#..", "..#..", "..#..", "..#.."],
    "↓": ["..#..", "..#..", "..#..", "..#..", "#.#.#", ".###.", "..#.."],
    "▶": ["#...", "##..", "###.", "####", "###.", "##..", "#..."],
    "◀": ["...#", "..##", ".###", "####", ".###", "..##", "...#"],
    "•": ["..", "..", "##", "##", "..", "..", ".."],
    ":": [".", ".", "#", ".", ".", "#", "."],
    ".": [".", ".", ".", ".", ".", ".", "#"],
    "…": [".....", ".....", ".....", ".....", ".....", ".....", "#.#.#"],
    "'": ["#", "#", ".", ".", ".", ".", "."],
    "\"": ["#.#", "#.#", "...", "...", "...", "...", "..."],
    "°": [".#.", "#.#", ".#.", "...", "...", "...", "..."],
    "^": [".#.", "#.#", "...", "...", "...", "...", "..."],
    "|": ["#", "#", "#", "#", "#", "#", "#"],
}

# --- Małe litery: 9 wierszy (3-11): 2 wznoszenia, 5 wysokości x, 2 zejścia ----
LOWER = {
    "a": [".....", ".....", ".###.", "....#", ".####", "#...#", ".####", ".....", "....."],
    "b": ["#....", "#....", "####.", "#...#", "#...#", "#...#", "####.", ".....", "....."],
    "c": ["....", "....", ".###", "#...", "#...", "#...", ".###", "....", "...."],
    "d": ["....#", "....#", ".####", "#...#", "#...#", "#...#", ".####", ".....", "....."],
    "e": [".....", ".....", ".###.", "#...#", "#####", "#....", ".###.", ".....", "....."],
    "f": ["..##", ".#..", "####", ".#..", ".#..", ".#..", ".#..", "....", "...."],
    "g": [".....", ".....", ".####", "#...#", "#...#", "#...#", ".####", "....#", ".###."],
    "h": ["#....", "#....", "####.", "#...#", "#...#", "#...#", "#...#", ".....", "....."],
    "i": ["#", ".", "#", "#", "#", "#", "#", ".", "."],
    "j": ["..#", "...", "..#", "..#", "..#", "..#", "..#", "#.#", ".#."],
    "k": ["#...", "#...", "#..#", "#.#.", "##..", "#.#.", "#..#", "....", "...."],
    "l": ["#.", "#.", "#.", "#.", "#.", "#.", ".#", "..", ".."],
    "m": [".....", ".....", "####.", "#.#.#", "#.#.#", "#.#.#", "#.#.#", ".....", "....."],
    "n": [".....", ".....", "####.", "#...#", "#...#", "#...#", "#...#", ".....", "....."],
    "o": [".....", ".....", ".###.", "#...#", "#...#", "#...#", ".###.", ".....", "....."],
    "p": [".....", ".....", "####.", "#...#", "#...#", "#...#", "####.", "#....", "#...."],
    "q": [".....", ".....", ".####", "#...#", "#...#", "#...#", ".####", "....#", "....#"],
    "r": ["....", "....", "#.##", "##..", "#...", "#...", "#...", "....", "...."],
    "s": [".....", ".....", ".####", "#....", ".###.", "....#", "####.", ".....", "....."],
    "t": [".#..", ".#..", "####", ".#..", ".#..", ".#..", "..##", "....", "...."],
    "u": [".....", ".....", "#...#", "#...#", "#...#", "#...#", ".####", ".....", "....."],
    "v": [".....", ".....", "#...#", "#...#", "#...#", ".#.#.", "..#..", ".....", "....."],
    "w": [".....", ".....", "#...#", "#...#", "#.#.#", "#.#.#", ".#.#.", ".....", "....."],
    "x": [".....", ".....", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", ".....", "....."],
    "y": [".....", ".....", "#...#", "#...#", "#...#", "#...#", ".####", "....#", ".###."],
    "z": [".....", ".....", "#####", "...#.", "..#..", ".#...", "#####", ".....", "....."],
    "ł": [".#.", ".#.", ".#.", ".##", "##.", ".#.", ".#.", "...", "..."],
    ",": ["..", "..", "..", "..", "..", "..", ".#", "#.", ".."],
    ";": ["..", "..", ".#", "..", "..", "..", ".#", "#.", ".."],
    "_": [".....", ".....", ".....", ".....", ".....", ".....", ".....", "#####", "....."],
}

# Polskie znaki składane z liter bazowych i znaków diakrytycznych.
ACUTE = {"Ć": "C", "Ń": "N", "Ó": "O", "Ś": "S", "Ź": "Z", "ć": "c", "ń": "n", "ó": "o", "ś": "s", "ź": "z"}
DOT = {"Ż": "Z", "ż": "z"}
OGONEK = {"Ą": "A", "Ę": "E", "ą": "a", "ę": "e"}


def _blank(w):
    return ["." * w for _ in range(CELL_H)]


def _set(rows, x, y):
    r = list(rows[y])
    r[x] = "#"
    rows[y] = "".join(r)


def _build():
    glyphs = {}
    for ch, rows in CAPS.items():
        w = len(rows[0])
        cell = _blank(w)
        for i, r in enumerate(rows):
            cell[CAP_TOP + i] = r
        glyphs[ch] = cell
    for ch, rows in LOWER.items():
        w = len(rows[0])
        cell = _blank(w)
        for i, r in enumerate(rows):
            cell[CAP_TOP + i] = r
        glyphs[ch] = cell
    for ch, base in ACUTE.items():
        cell = list(glyphs[base])
        x = len(cell[0]) // 2
        top = 0 if ch.isupper() else 2      # wielkie: wiersze 0-1, małe: 2-3 (z 1 px przerwy)
        _set(cell, x + 1, top)
        _set(cell, x, top + 1)
        glyphs[ch] = cell
    for ch, base in DOT.items():
        cell = list(glyphs[base])
        _set(cell, len(cell[0]) // 2, 1 if ch.isupper() else 3)
        glyphs[ch] = cell
    for ch, base in OGONEK.items():
        cell = list(glyphs[base])
        w = len(cell[0])
        _set(cell, w - 2, 10)
        _set(cell, w - 2, 11)
        _set(cell, w - 1, 11)
        glyphs[ch] = cell
    glyphs[" "] = _blank(SPACE_WIDTH)
    return glyphs


GLYPHS = _build()
NOTDEF = _blank(5)
for _i, _r in enumerate(["#####", "#...#", "#...#", "#...#", "#...#", "#...#", "#####"]):
    NOTDEF[CAP_TOP + _i] = _r


def glyph(ch):
    return GLYPHS.get(ch, NOTDEF)


def text_width(text, scale=1):
    if not text:
        return 0
    return (sum(len(glyph(c)[0]) + SPACING for c in text) - SPACING) * scale


def draw(img, x, y, text, color, scale=1, center=False):
    """Rysuje tekst na obrazie Pillow; y = górna krawędź 12-wierszowej komórki."""
    if center:
        x -= text_width(text, scale) // 2
    col = tuple(color) if len(color) == 4 else (color[0], color[1], color[2], 255)
    px = img.load()
    for ch in text:
        g = glyph(ch)
        for gy, row in enumerate(g):
            for gx, bit in enumerate(row):
                if bit == "#":
                    for sy in range(scale):
                        for sx in range(scale):
                            X, Y = x + gx * scale + sx, y + gy * scale + sy
                            if 0 <= X < img.width and 0 <= Y < img.height:
                                px[X, Y] = col
        x += (len(g[0]) + SPACING) * scale


def build_ttf(path, unit=100):
    """Zapisuje czcionkę TTF (wymaga: pip install fonttools)."""
    from fontTools.fontBuilder import FontBuilder
    from fontTools.pens.ttGlyphPen import TTGlyphPen

    upm = CELL_H * unit
    chars = sorted(GLYPHS.keys(), key=ord)
    names = {ch: ("space" if ch == " " else "uni%04X" % ord(ch)) for ch in chars}
    order = [".notdef"] + [names[c] for c in chars]

    def outline_of(rows):
        pen = TTGlyphPen(None)
        xmin = None
        for r, row in enumerate(rows):
            y_top = (BASELINE - r) * unit
            y_bot = y_top - unit
            x = 0
            while x < len(row):
                if row[x] == "#":
                    x0 = x
                    while x < len(row) and row[x] == "#":
                        x += 1
                    # Kontur zgodny z ruchem wskazówek zegara (zewnętrzny w TrueType).
                    pen.moveTo((x0 * unit, y_bot))
                    pen.lineTo((x0 * unit, y_top))
                    pen.lineTo((x * unit, y_top))
                    pen.lineTo((x * unit, y_bot))
                    pen.closePath()
                    xmin = x0 if xmin is None else min(xmin, x0)
                else:
                    x += 1
        return pen.glyph(), (xmin or 0) * unit

    glyf, metrics = {}, {}
    g, lsb = outline_of(NOTDEF)
    glyf[".notdef"] = g
    metrics[".notdef"] = ((len(NOTDEF[0]) + SPACING) * unit, lsb)
    for ch in chars:
        rows = GLYPHS[ch]
        g, lsb = outline_of(rows)
        glyf[names[ch]] = g
        metrics[names[ch]] = ((len(rows[0]) + SPACING) * unit, lsb)

    asc = BASELINE * unit
    desc = (CELL_H - BASELINE) * unit
    fb = FontBuilder(upm, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap({ord(c): names[c] for c in chars})
    fb.setupGlyf(glyf)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=asc, descent=-desc, lineGap=0)
    fb.setupNameTable({
        "copyright": "Copyright 2026 The Rev Garage Project Authors",
        "familyName": "Rev Pixel",
        "styleName": "Regular",
        "uniqueFontIdentifier": "RevPixel-Regular-1.000",
        "fullName": "Rev Pixel Regular",
        "psName": "RevPixel-Regular",
        "version": "Version 1.000",
        "licenseDescription": "This Font Software is licensed under the SIL Open Font License, Version 1.1.",
        "licenseInfoURL": "https://openfontlicense.org",
    })
    fb.setupOS2(sTypoAscender=asc, sTypoDescender=-desc, sTypoLineGap=0,
                usWinAscent=asc, usWinDescent=desc, sxHeight=5 * unit, sCapHeight=7 * unit,
                fsType=0, achVendID="RGAR")
    fb.setupPost()
    # Stałe znaczniki czasu -> plik identyczny przy każdym uruchomieniu.
    fb.updateHead(created=3850000000, modified=3850000000)
    fb.font.recalcTimestamp = False
    fb.save(str(path))
