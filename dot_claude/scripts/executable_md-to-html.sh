#!/bin/bash
# Turns a Markdown draft into an HTML page next to it and opens it in the
# browser. Copying from the page keeps tables and bold when pasted into editors
# that ignore pasted Markdown (JIRA, Confluence), and plain text elsewhere.
# Usage: md-to-html.sh <draft.md>   (writes <draft>.html beside it)
set -euo pipefail
draft="$1"
page="${draft%.md}.html"
python3 -I - "$draft" "$page" <<'PY'
import html, re, sys
text = open(sys.argv[1], encoding="utf-8").read()
title = next((l[2:] for l in text.splitlines() if l.startswith("# ")), "Draft")
body = text.split("\n---\n", 1)[1] if "\n---\n" in text else text
lines = body.strip().split("\n")

def inline(t):
    t = html.escape(t)
    t = re.sub(r"!\[(.*?)\]\((.+?)\)", r'<img alt="\1" src="\2">', t)
    t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"`(.+?)`", r"<code>\1</code>", t)
    return re.sub(r"\[(.+?)\]\((https?://[^)]+)\)", r'<a href="\2">\1</a>', t)

out, i = [], 0
while i < len(lines):
    line = lines[i]
    if line.startswith("|"):
        rows = []
        while i < len(lines) and lines[i].startswith("|"):
            if not re.match(r"^\|[\s:|-]+\|$", lines[i]):
                rows.append([c.strip() for c in lines[i].strip("|").split("|")])
            i += 1
        head = "".join(f"<th>{inline(c)}</th>" for c in rows[0])
        cells = "".join("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in r) + "</tr>" for r in rows[1:])
        out.append(f"<table><tr>{head}</tr>{cells}</table>")
        continue
    if line.startswith("- "):
        items = []
        while i < len(lines) and lines[i].startswith("- "):
            items.append(f"<li>{inline(lines[i][2:])}</li>")
            i += 1
        out.append("<ul>" + "".join(items) + "</ul>")
        continue
    heading = re.match(r"^(#{1,6})\s+(.*)", line)
    if heading:
        level = len(heading.group(1))
        out.append(f"<h{level}>{inline(heading.group(2))}</h{level}>")
    elif line.startswith("> "):
        out.append(f"<blockquote><p>{inline(line[2:])}</p></blockquote>")
    elif line.strip():
        out.append(f"<p>{inline(line)}</p>")
    i += 1

style = """body{font:15px/1.6 -apple-system,sans-serif;max-width:760px;margin:24px auto;padding:0 16px;color:#1c1f24;background:#fff}
table{border-collapse:collapse;margin:8px 0}th,td{border:1px solid #c8ccd2;padding:4px 10px;text-align:left}
th{background:#eef1f5}img{max-width:100%;border:1px solid #d9dee5}blockquote{margin:8px 0;padding-left:12px;border-left:3px solid #c8ccd2;color:#5b6470}"""
page = f'<!doctype html><html><head><meta charset="utf-8"><title>{html.escape(title)}</title><style>{style}</style></head><body>{"".join(out)}</body></html>'
open(sys.argv[2], "w", encoding="utf-8").write(page)
PY
open "$page"
echo "$page"
