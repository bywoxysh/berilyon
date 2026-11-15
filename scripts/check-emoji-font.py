#!/usr/bin/env python3
"""Check the bundled color font shapes every catalog entry as one glyph.

Optional verification tools: pip install fonttools uharfbuzz
These are not runtime or application dependencies.
"""
import json
from pathlib import Path

try:
    from fontTools.ttLib import TTFont
    import uharfbuzz as hb
except ImportError as exc:
    raise SystemExit("Install verification tools: pip install fonttools uharfbuzz") from exc

assets = Path(__file__).resolve().parents[1] / "apps/flutter/assets"
font_path = assets / "fonts/Noto-COLRv1.ttf"
font = hb.Font(hb.Face(font_path.read_bytes()))
tables = TTFont(font_path)
assert "COLR" in tables and tables["COLR"].version == 1, "Expected a COLRv1 color font"
catalog = json.loads((assets / "emoji/catalog.json").read_text())
failures = []
for text, _, label, _ in catalog["entries"]:
    buffer = hb.Buffer()
    buffer.add_str(text)
    buffer.guess_segment_properties()
    hb.shape(font, buffer)
    glyphs = [glyph.codepoint for glyph in buffer.glyph_infos]
    if len(glyphs) != 1 or glyphs[0] == 0:
        failures.append((text, label, glyphs))
if failures:
    raise SystemExit(f"Font coverage failures ({len(failures)}): {failures[:20]}")
print(f"PASS: all {len(catalog['entries'])} emoji sequences shape to one non-missing color glyph")
print(tables["name"].getDebugName(5))
