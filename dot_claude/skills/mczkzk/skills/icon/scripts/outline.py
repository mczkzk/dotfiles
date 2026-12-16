"""Turn letters into SVG outlines, so the icon's source needs no font to be drawn.

    uv run --with fonttools python3 outline.py FONT.ttf "Aあ" [--wght 900]

Prints, per letter, its bounds (left, bottom, right, top; y goes up, in units of the font's em)
and the path. To place a letter with its bottom line at (X, Y) and its middle at X:
    <path transform="translate(X Y) scale(S -S) translate(-MIDDLE 0)" d="..."/>
where MIDDLE = (left + right) / 2 and S = wanted height / (top - bottom).
"""
import argparse
from fontTools.ttLib import TTFont
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("font")
    parser.add_argument("text")
    parser.add_argument("--wght", type=float, help="weight, for a font that holds all weights in one file")
    args = parser.parse_args()
    font = TTFont(args.font, fontNumber=0)
    if args.wght and "fvar" in font:
        from fontTools.varLib.instancer import instantiateVariableFont
        font = instantiateVariableFont(font, {"wght": args.wght})
    glyphs, names = font.getGlyphSet(), font.getBestCmap()
    print("em", font["head"].unitsPerEm)
    for letter in args.text:
        glyph = glyphs[names[ord(letter)]]
        bounds, path = BoundsPen(glyphs), SVGPathPen(glyphs, ntos=lambda value: str(round(value)))
        glyph.draw(bounds); glyph.draw(path)
        print(letter, bounds.bounds)
        print(path.getCommands())

main()
