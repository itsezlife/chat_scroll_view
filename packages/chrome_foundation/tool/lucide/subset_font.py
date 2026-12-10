"""Subsets the Lucide icon font to the icons the chrome uses.

    python3 -I tool/lucide/subset_font.py <lucide-static>/font/lucide.ttf

from the package root, with fontTools installed (`pip install fonttools`),
where <lucide-static> is the unpacked lucide-static release named in
tool/generate_lucide_glyphs.dart (its tarball's sha256 is in
lib/src/icons/lucide/LICENSE.md). The icons are the generator's `icons` list,
their code points tool/lucide/codepoints.json (the release's
font/codepoints.json, verbatim). Writes fonts/lucide.ttf; the same release
gives the same bytes.
"""

import json
import pathlib
import re
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

root = pathlib.Path(__file__).resolve().parent.parent.parent
generator = (root / 'tool' / 'generate_lucide_glyphs.dart').read_text()
listed = re.search(r'const List<String> icons = \[(.*?)\];', generator, re.S)
names = re.findall(r"'([a-z0-9-]+)'", listed.group(1))
codepoints = json.loads((root / 'tool' / 'lucide' / 'codepoints.json').read_text())

# The timestamps stay the release's, so a rerun writes the same bytes.
font = TTFont(sys.argv[1], recalcTimestamp=False)
# The ligature table is unused (icons are drawn by code point) and its
# lookups do not survive subsetting.
del font['GSUB']
options = subset.Options()
options.layout_features = []
options.hinting = False
options.notdef_outline = True
options.name_IDs = ['*']
subsetter = subset.Subsetter(options)
subsetter.populate(unicodes=[codepoints[name] for name in names])
subsetter.subset(font)
# The release's horizontal metrics give every glyph a left side bearing of 0
# while its outline starts where the SVG's does (a circle of the 24 grid at
# 1, 42 units in). Flutter draws the outline where it is, whatever the side
# bearing says (measured on Android and macOS: no glyph moves), so this only
# makes the table say what TrueType defines: the outline's left edge.
glyf = font['glyf']
hmtx = font['hmtx']
for name in font.getGlyphOrder():
    glyph = glyf[name]
    glyph.recalcBounds(glyf)
    advance, _ = hmtx[name]
    hmtx[name] = (advance, getattr(glyph, 'xMin', 0))
# The line is the em box, as an icon's is: the release adds a line gap of
# 90 units (and a Windows ascent past the em to match). An icon's box keeps
# its glyph centred either way (measured), so this too only tidies the
# metrics.
os2 = font['OS/2']
os2.sTypoLineGap = 0
os2.usWinAscent = font['hhea'].ascent
os2.usWinDescent = -font['hhea'].descent
font.save(root / 'fonts' / 'lucide.ttf')
print(f'wrote fonts/lucide.ttf: {len(names)} icons')
