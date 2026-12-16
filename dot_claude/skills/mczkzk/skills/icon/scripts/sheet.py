"""Put icon candidates on one page: large, and at the small sizes they are really seen at.

    python3 sheet.py --out DIR/sheet.html [--real RESEARCH_DIR --pick 01,04,09] a.svg "A label" b.svg "B label" ...

Each candidate is shown at 256 px, then at 96, 48, 32 and 16 px on a dark and on a light ground.
With --real, a last row places the candidates beside real icons fetched by store_icons.py, which is
where an icon that looks fine alone turns out to be one more red square.
"""
import argparse, html, pathlib

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", required=True)
    parser.add_argument("--real")
    parser.add_argument("--pick", default="")
    parser.add_argument("pairs", nargs="+", help="file label file label ...")
    args = parser.parse_args()
    pairs = list(zip(args.pairs[0::2], args.pairs[1::2]))
    uri = lambda path: pathlib.Path(path).resolve().as_uri()
    def small(path, ground):
        images = "".join(f'<img src="{uri(path)}" width="{size}">' for size in (96, 48, 32, 16))
        return (f'<div style="background:{ground};padding:12px;display:flex;gap:18px;'
                f'align-items:center;justify-content:center">{images}</div>')
    columns = "".join(
        f'<div style="padding:16px;text-align:center"><div style="background:#e9e9ee;padding:16px">'
        f'<img src="{uri(path)}" width="256"></div>{small(path, "#1e1e22")}{small(path, "#f2f2f4")}'
        f"<b>{html.escape(label)}</b></div>" for path, label in pairs)
    beside = ""
    if args.real:
        folder = pathlib.Path(args.real) / "img"
        numbers = [n for n in args.pick.split(",") if n] or sorted(p.name for p in folder.iterdir())[:8]
        real = "".join(f'<img src="{uri(folder / n)}" width="72" height="72" style="border-radius:16px">' for n in numbers)
        mine = "".join(f'<img src="{uri(path)}" width="90" style="margin:-9px">' for path, _ in pairs)
        beside = f'<div style="display:flex;gap:10px;padding:16px;background:#e9e9ee;align-items:center">{real}{mine}</div>'
    pathlib.Path(args.out).write_text(
        '<html><meta charset="utf-8"><body style="margin:0;font:14px -apple-system,'Hiragino Sans',sans-serif;background:#fff">'
        f'<div style="display:flex">{columns}</div>{beside}</body></html>')
    print(f"{args.out}  (shot.sh size: {len(pairs) * 320} x {700 if args.real else 590})")

main()
