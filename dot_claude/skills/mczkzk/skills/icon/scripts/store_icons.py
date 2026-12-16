"""Fetch the real icons of existing apps from the App Store's public search, to look at a genre.

    python3 store_icons.py --out DIR [--country jp] "Adobe Acrobat Reader" "mac:PDF Expert" ...

A term starting with "mac:" searches Mac apps; the rest search iPhone/iPad apps (most apps have
one). Writes DIR/img/NN, DIR/list.tsv and DIR/real.html (all icons on one page).
The terms go to Apple: pass names of existing apps only, never the name of the user's project.
"""
import argparse, html, json, pathlib, urllib.parse, urllib.request

def search(term, entity, country):
    query = urllib.parse.urlencode({"term": term, "entity": entity, "limit": 1, "country": country})
    with urllib.request.urlopen(f"https://itunes.apple.com/search?{query}", timeout=20) as response:
        results = json.load(response).get("results", [])
    return results[0] if results else None

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", required=True)
    parser.add_argument("--country", default="jp")
    parser.add_argument("terms", nargs="+")
    args = parser.parse_args()
    out = pathlib.Path(args.out); (out / "img").mkdir(parents=True, exist_ok=True)
    rows, seen = [], set()
    for term in args.terms:
        entity, name = ("macSoftware", term[4:]) if term.startswith("mac:") else ("software", term)
        found = search(name, entity, args.country)
        if not found:
            print(f"not found: {term}"); continue
        if found["trackId"] in seen:
            print(f"same app again: {term} -> {found['trackName']}"); continue
        seen.add(found["trackId"])
        number = f"{len(rows) + 1:02d}"
        url = found.get("artworkUrl512") or found.get("artworkUrl100")
        urllib.request.urlretrieve(url, out / "img" / number)
        rows.append((number, found["trackName"], found.get("primaryGenreName", "")))
        # The search returns its best guess: check that it is the app that was meant.
        print(f"{number}  {term}  ->  {found['trackName']}  ({rows[-1][2]})")
    (out / "list.tsv").write_text("".join("\t".join(row) + "\n" for row in rows))
    cells = "".join(
        f'<div style="width:150px;text-align:center;font:11px -apple-system,'Hiragino Sans',sans-serif">'
        f'<img src="img/{number}" width="120" height="120" style="border-radius:26px"><br>'
        f"{number} {html.escape(name[:24])}</div>" for number, name, _ in rows)
    (out / "real.html").write_text(
        '<html><meta charset="utf-8"><body style="margin:0;background:#e9e9ee">'
        f'<div style="display:flex;flex-wrap:wrap;gap:14px;padding:16px">{cells}</div></body></html>')
    lines = -(-len(rows) // 8)
    print(f"{out / 'real.html'}  (shot.sh size: 1340 x {lines * 175 + 40})")

main()
