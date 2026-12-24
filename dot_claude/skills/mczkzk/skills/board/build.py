#!/usr/bin/env python3
"""Build the task board page from one board.json.

Usage: build.py [path/to/board.json]   (default: ~/work-board/board.json)
Writes index.html next to board.json.
"""
import datetime
import html
import json
import os
import pathlib
import re
import sys
import urllib.parse

path = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/work-board/board.json")
board = json.load(open(path, encoding="utf-8"))
out_dir = os.path.dirname(path)


def ticket_url(key):
    return board["ticket_url"].format(key=key)


esc = html.escape


def draft_html(draft):
    """Link to one post on a page made by md-to-html.sh. draft is "<page path>#<post title without the number>"."""
    page_path, title = draft.split("#", 1)
    page_path = pathlib.Path(page_path).expanduser()
    anchor = re.sub(r"\s+", "-", title.strip())
    if not page_path.is_file() or f'id="{esc(anchor)}"' not in page_path.read_text(encoding="utf-8"):
        print(f"warning: draft not found (posted, or renamed?): {draft}", file=sys.stderr)
    url = page_path.as_uri() + "#" + urllib.parse.quote(anchor)
    return f'<div class="draft">下書き: <a href="{esc(url)}" target="drafts">{esc(title)}</a></div>'


def item_html(item):
    parts = ["<li>"]
    if item.get("area"):
        parts.append(f'<span class="area">{esc(item["area"])}</span>')
    parts.append(f'<b>{esc(item["title"])}</b>')
    if item.get("en"):
        parts.append(f'<div class="en">{esc(item["en"])}</div>')
    if item.get("body"):
        parts.append(f'<div>{item["body"]}</div>')  # body is trusted HTML written by the board owner
    keys = " ".join(f'<a href="{esc(ticket_url(k))}">{esc(k)}</a>' for k in item.get("tickets", []))
    parts.extend(map(draft_html, item.get("drafts", [])))
    if keys:
        parts.append(f'<div class="keys">{keys}</div>')
    return "".join(parts) + "</li>"


columns = []
for i, col in enumerate(board["columns"]):
    items = [item for item in board["items"] if item["col"] == col["id"]]
    columns.append(
        f'<div class="col{" me" if i == 0 else ""}"><h2>{esc(col["title"])}</h2>'
        f'<span class="count">{len(items)} 件</span><ul>{"".join(map(item_html, items))}</ul></div>'
    )

pages = "".join(
    f'<div><h3>{esc(group["group"])}</h3><ul>'
    + "".join(f'<li><a href="{esc(link["url"])}">{esc(link["title"])}</a></li>' for link in group["links"])
    + "</ul></div>"
    for group in board.get("pages", [])
)

page = f"""<title>{esc(board["title"])}</title>
<meta name="claude:viewport-fit-sides" content="cover">
<style>
  :root {{ --ink: #1c1f24; --sub: #5b6470; --line: #d9dee5; --bg: #f6f7f9; --card: #ffffff; --accent: #c8102e; --link: #1a56b0; }}
  @media (prefers-color-scheme: dark) {{ :root:not([data-theme="light"]) {{ --ink: #e6e8ec; --sub: #9aa3b0; --line: #2e333b; --bg: #111317; --card: #1a1d22; --accent: #ff5a6e; --link: #7fb0ff; }} }}
  :root[data-theme="dark"] {{ --ink: #e6e8ec; --sub: #9aa3b0; --line: #2e333b; --bg: #111317; --card: #1a1d22; --accent: #ff5a6e; --link: #7fb0ff; }}
  * {{ box-sizing: border-box; }}
  body {{ margin: 0; background: var(--bg); color: var(--ink); font: 15px/1.7 -apple-system, "Hiragino Sans", "Yu Gothic UI", sans-serif; }}
  main {{ max-width: 1200px; margin: 0 auto; padding-block: 24px 64px; padding-left: max(16px, env(safe-area-inset-left, 0px)); padding-right: max(16px, env(safe-area-inset-right, 0px)); }}
  h1 {{ font-size: 24px; margin: 0; }}
  .lead {{ color: var(--sub); margin: 4px 0 20px; }}
  a {{ color: var(--link); }}
  .board {{ display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 16px; align-items: start; }}
  @media (max-width: 800px) {{ .board {{ grid-template-columns: 1fr; }} }}
  .col {{ background: var(--card); border: 1px solid var(--line); border-radius: 10px; padding: 16px; }}
  .col.me {{ border: 2px solid var(--accent); }}
  .col h2 {{ font-size: 17px; margin: 0 0 6px; }}
  .count {{ display: inline-block; background: var(--line); border-radius: 6px; padding: 0 10px; font-weight: 700; font-size: 13px; }}
  .me .count {{ background: var(--accent); color: #fff; }}
  .col ul {{ list-style: none; margin: 12px 0 0; padding: 0; }}
  .col li {{ border-top: 1px solid var(--line); padding: 12px 0; overflow-wrap: anywhere; }}
  .area {{ display: block; color: var(--sub); font-size: 12px; }}
  .en {{ color: var(--sub); font-size: 13px; font-style: italic; }}
  .keys, .draft {{ font-size: 13px; }}
  .keys a {{ margin-right: 8px; white-space: nowrap; }}
  .pages-title {{ font-size: 17px; margin: 28px 0 8px; }}
  .pages {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap: 8px 24px; background: var(--card); border: 1px solid var(--line); border-radius: 10px; padding: 8px 16px 16px; }}
  .pages h3 {{ font-size: 13px; color: var(--sub); margin: 8px 0 2px; }}
  .pages ul {{ margin: 0; padding-left: 18px; }}
</style>
<main>
  <h1>{esc(board["title"])}</h1>
  <p class="lead">{esc(datetime.datetime.now().strftime("%Y-%m-%d %H:%M"))} 時点{" 。 " + board["note"] if board.get("note") else ""}</p>
  <div class="board">{"".join(columns)}</div>
  {'<h2 class="pages-title">解説ページ</h2><div class="pages">' + pages + "</div>" if pages else ""}
</main>
<script>
  // Browsers block links to local files from a published page, so only the title stays there
  if (location.protocol !== "file:") document.querySelectorAll(".draft a").forEach((a) => a.replaceWith(a.textContent));
</script>
"""

open(os.path.join(out_dir, "index.html"), "w", encoding="utf-8").write(page)
