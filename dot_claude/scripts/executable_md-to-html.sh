#!/bin/bash
# Turns a Markdown draft into an HTML page next to it and opens it in the
# browser. Editors such as Slack, JIRA and Confluence do not format pasted
# Markdown, so each post gets a copy button that puts the formatted version
# (bold, lists, tables, links) and a plain text version on the clipboard.
#
# Draft layout:
#   Everything after the first line that is only "---" becomes the page.
#   A "### " heading followed directly by "> " lines starts one post with its
#   own copy button. The "> " lines are notes for the sender (where to post,
#   who to mention) and are not copied.
#   A "### " heading without notes stays a normal heading inside the post,
#   and a page without any post heading is one post (kept as before, for JIRA comments).
#   Posts get an empty line between blocks separated by a blank line, because Slack drops paragraph spacing on paste.
#   Blocks written on consecutive lines (a bold line and its list) stay together.
#   Consecutive lines form one paragraph with line breaks, a blank line starts a new one.
#   Also supported: "> " quotes, ``` code blocks, `code`, ~~strike~~, tables, links.
#
# Usage: md-to-html.sh <draft.md>   (writes <draft>.html beside it)
set -euo pipefail
draft="$1"
page="${draft%.md}.html"
python3 -I - "$draft" "$page" <<'PY'
import html, re, sys
text = open(sys.argv[1], encoding="utf-8").read()
title = next((l[2:] for l in text.splitlines() if l.startswith("# ")), "Draft")
body = text.split("\n---\n", 1)[1] if "\n---\n" in text else text

def inline(t):
    t = html.escape(t)
    t = re.sub(r"!\[(.*?)\]\((.+?)\)", r'<img alt="\1" src="\2">', t)
    t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"~~(.+?)~~", r"<s>\1</s>", t)
    t = re.sub(r"`(.+?)`", r"<code>\1</code>", t)
    t = re.sub(r"\[(.+?)\]\((https?://[^)]+)\)", r'<a href="\2">\1</a>', t)
    # Bare links stay clickable after pasting
    return re.sub(r'(?<!href=")(?<!">)(https?://[^\s<]+)', r'<a href="\1">\1</a>', t)

def render(lines, gap=False):
    # gap: Slack drops the space between pasted paragraphs, so posts get an explicit empty line between blocks
    # gaps[n] is True when a blank line came before block n, so blocks written right after each other stay together
    out, gaps, para, i = [], [], [], 0
    blank = [True]
    def add(block):
        out.append(block)
        gaps.append(blank[0])
        blank[0] = False
    def flush():
        if para:
            add("<p>" + "<br>".join(inline(l) for l in para) + "</p>")
            para.clear()
    while i < len(lines):
        line = lines[i]
        if line.startswith("```"):
            flush()
            code = []
            i += 1
            while i < len(lines) and not lines[i].startswith("```"):
                code.append(lines[i])
                i += 1
            add("<pre><code>" + html.escape("\n".join(code)) + "</code></pre>")
            i += 1
            continue
        if line.startswith("> "):
            flush()
            quote = []
            while i < len(lines) and lines[i].startswith("> "):
                quote.append(inline(lines[i][2:]))
                i += 1
            add("<blockquote><p>" + "<br>".join(quote) + "</p></blockquote>")
            continue
        if line.startswith("|"):
            flush()
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                if not re.match(r"^\|[\s:|-]+\|$", lines[i]):
                    rows.append([c.strip() for c in lines[i].strip("|").split("|")])
                i += 1
            head = "".join(f"<th>{inline(c)}</th>" for c in rows[0])
            cells = "".join("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in r) + "</tr>" for r in rows[1:])
            add(f"<table><tr>{head}</tr>{cells}</table>")
            continue
        if re.match(r"^(- |\d+\. )", line):
            flush()
            ordered = not line.startswith("- ")
            items = []
            while i < len(lines) and re.match(r"^(- |\d+\. )", lines[i]):
                item = re.sub(r"^(- |\d+\. )", "", lines[i])
                items.append(f"<li>{inline(item)}</li>")
                i += 1
            tag = "ol" if ordered else "ul"
            add(f"<{tag}>" + "".join(items) + f"</{tag}>")
            continue
        heading = re.match(r"^(#{1,6})\s+(.*)", line)
        if heading:
            flush()
            level = len(heading.group(1))
            add(f"<h{level}>{inline(heading.group(2))}</h{level}>")
        elif line.strip():
            para.append(line)
        else:
            flush()
            blank[0] = True
        i += 1
    flush()
    if not gap:
        return "".join(out)
    return "".join(("<p><br></p>" if n and g else "") + b for n, (b, g) in enumerate(zip(out, gaps)))

def card(heading, lines, gap=True):
    notes = []
    while lines and (lines[0].startswith("> ") or not lines[0].strip()):
        if lines[0].startswith("> "):
            notes.append(f"<div class=note>{inline(lines[0][2:])}</div>")
        lines = lines[1:]
    head = f"<h3>{inline(heading)}</h3>" if heading else ""
    return (f'<section class=card>{head}{"".join(notes)}'
            f'<button onclick="copyPost(this)">コピー</button><span class=done></span>'
            f'<div class=post>{render(lines, gap)}</div></section>')

lines = body.strip().split("\n")
# Slack rewrites these on paste, so warn before the draft is copied
for n, l in enumerate(lines, 1):
    if re.match(r"^\*\*\d+\. ", l):
        print(f"warning line {n}: a bold line starting with a number becomes a numbered list in Slack (use ① or a word)", file=sys.stderr)
    if re.search(r"\d:\d{2}:\d", l):
        print(f"warning line {n}: a time with seconds like 17:18:19 turns :18: into an emoji in Slack (drop the seconds)", file=sys.stderr)
starts =[i for i, l in enumerate(lines)
          if l.startswith("### ") and i + 1 < len(lines) and lines[i + 1].startswith("> ")]
if starts:
    parts = [render(lines[:starts[0]])]
    for n, s in enumerate(starts):
        end = starts[n + 1] if n + 1 < len(starts) else len(lines)
        # A level 1 or 2 heading ends the post and continues as plain page content
        stop = next((j for j in range(s + 1, end) if re.match(r"^#{1,2}\s", lines[j])), end)
        parts.append(card(lines[s][4:], lines[s + 1:stop]))
        parts.append(render(lines[stop:end]))
    content = "".join(parts)
else:
    content = card("", lines, gap=False)

style = """body{font:15px/1.6 -apple-system,sans-serif;max-width:760px;margin:24px auto;padding:0 16px;color:#1c1f24;background:#fff}
table{border-collapse:collapse;margin:8px 0}th,td{border:1px solid #c8ccd2;padding:4px 10px;text-align:left}
th{background:#eef1f5}img{max-width:100%;border:1px solid #d9dee5}blockquote{margin:8px 0;padding-left:12px;border-left:3px solid #c8ccd2;color:#5b6470}
.card{border:1px solid #d9dee5;border-radius:8px;padding:12px 16px;margin:16px 0}.card h3{margin:0 0 6px}
.note{color:#5b6470;font-size:13px}.post{border-top:1px dashed #d9dee5;margin-top:8px;padding-top:4px}
button{font:inherit;padding:4px 18px;margin-top:8px;border:1px solid #1d6fd6;background:#1d6fd6;color:#fff;border-radius:6px;cursor:pointer}
.done{margin-left:10px;color:#2a7a3b;font-size:13px}pre{background:#f4f5f7;padding:8px 12px;overflow-x:auto}.post p{margin:0}"""
script = """
async function copyPost(button) {
  const post = button.parentElement.querySelector('.post');
  const done = button.parentElement.querySelector('.done');
  try {
    await navigator.clipboard.write([new ClipboardItem({
      'text/html': new Blob([post.innerHTML], {type: 'text/html'}),
      'text/plain': new Blob([post.innerText], {type: 'text/plain'}),
    })]);
  } catch (e) {
    // Some browsers refuse the clipboard API on local files, so copy the selection instead
    const range = document.createRange();
    range.selectNodeContents(post);
    const selection = getSelection();
    selection.removeAllRanges();
    selection.addRange(range);
    document.execCommand('copy');
    selection.removeAllRanges();
  }
  done.textContent = 'コピーしました。メンションは貼ったあと打ち直す';
  setTimeout(() => { done.textContent = ''; }, 4000);
}"""
page = (f'<!doctype html><html><head><meta charset="utf-8"><title>{html.escape(title)}</title>'
        f'<style>{style}</style></head><body><h1>{html.escape(title)}</h1>{content}<script>{script}</script></body></html>')
open(sys.argv[2], "w", encoding="utf-8").write(page)
PY
open "$page"
echo "$page"
