#!/usr/bin/env python3
"""Tnie duże pliki eksportu Web na części dla Cloudflare Pages (limit 25 MiB na plik).

Cloudflare Pages nie przyjmuje plików większych niż 25 MiB, a silnik Godota (index.wasm)
ma ok. 38 MiB. Skrypt dzieli każdy za duży plik .wasm albo .pck na części (index.wasm → index.0.wasm,
index.1.wasm, ...; rozszerzenie zostaje, więc Cloudflare kompresuje części jak wasm),
usuwa oryginał i dopisuje do index.html listę części (window.rgParts). Skrypt w szablonie
strony web/shell.html podmienia wtedy fetch() tych plików na pobranie części
i sklejenie ich w przeglądarce. Bez listy części (lokalnie, inne hostingi) nic się nie zmienia.

Użycie: python3 tools/split_web_build.py build/cloudflare [--limit-mib 24]
"""
import argparse
import json
import sys
from pathlib import Path

# Pliki, które loader Godota pobiera przez fetch() (silnik i paczka gry).
SPLITTABLE = {".wasm", ".pck"}


def split_file(path: Path, limit: int) -> list[str]:
    data = path.read_bytes()
    stem, ext = path.name.split(".", 1)[0], path.suffix
    parts = []
    for n, start in enumerate(range(0, len(data), limit)):
        part = path.with_name(f"{stem}.{n}{ext}")
        part.write_bytes(data[start:start + limit])
        parts.append(part.name)
    path.unlink()
    return parts


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("build_dir", type=Path)
    ap.add_argument("--limit-mib", type=float, default=24.0)
    args = ap.parse_args()
    limit = int(args.limit_mib * 1024 * 1024)
    html = args.build_dir / "index.html"
    if not html.is_file():
        print(f"Brak {html}", file=sys.stderr)
        return 1

    manifest = {}
    for f in sorted(args.build_dir.iterdir()):
        if not f.is_file() or f.stat().st_size <= limit:
            continue
        size = f.stat().st_size
        if f.suffix not in SPLITTABLE:
            # Inne pliki strona ładuje bez fetch() (np. <script>), więc części by nie zadziałały.
            print(f"{f.name} ({size / 1048576:.1f} MiB) przekracza limit, a nie da się go pociąć",
                  file=sys.stderr)
            return 1
        manifest[f.name] = split_file(f, limit)
        print(f"{f.name} ({size / 1048576:.1f} MiB) → {', '.join(manifest[f.name])}")
    if not manifest:
        print("Żaden plik nie przekracza limitu, nic do cięcia.")
        return 0

    text = html.read_text(encoding="utf-8")
    if text.count("</head>") != 1:
        print("index.html: nie znaleziono dokładnie jednego </head>", file=sys.stderr)
        return 1
    tag = f"<script>window.rgParts = {json.dumps(manifest)};</script>\n"
    html.write_text(text.replace("</head>", tag + "</head>"), encoding="utf-8")
    print("Lista części dopisana do index.html.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
