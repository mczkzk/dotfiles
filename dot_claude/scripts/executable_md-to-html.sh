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
#   A note "> 添付 <path>" (one file per line, relative to the draft) lists a file to attach.
#   The post then gets a button that puts those files on the clipboard through copy-server.py
#   (a page cannot copy files itself). Without the server it copies the command to run instead.
#   Each post can be linked as <page>.html#<title without the number, spaces as ->.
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
import html, json, pathlib, re, secrets, shlex, sys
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
            # A numbered line and a bullet right below it are two lists, and the next number continues from its own value
            kind = r"^\d+\. " if ordered else r"^- "
            first = int(line.split(".")[0]) if ordered else 1
            while i < len(lines) and re.match(kind, lines[i]):
                item = inline(re.sub(r"^(- |\d+\. )", "", lines[i]))
                i += 1
                # Indented bullets right below an item become its sub-list (one level)
                sub = []
                while i < len(lines) and re.match(r"^\s+- ", lines[i]):
                    sub.append(f"<li>{inline(lines[i].lstrip()[2:])}</li>")
                    i += 1
                items.append(f"<li>{item}" + ("<ul>" + "".join(sub) + "</ul>" if sub else "") + "</li>")
            tag = "ol" if ordered else "ul"
            start = f' start="{first}"' if first != 1 else ""
            add(f"<{tag}{start}>" + "".join(items) + f"</{tag}>")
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
    attachments = []
    while lines and (lines[0].startswith("> ") or not lines[0].strip()):
        if lines[0].startswith("> 添付 "):
            path = (pathlib.Path(sys.argv[1]).resolve().parent / lines[0][5:].strip()).resolve()
            if not path.is_file():
                print(f"warning: attachment not found: {path}", file=sys.stderr)
            attachments.append(path)
        elif lines[0].startswith("> "):
            notes.append(f"<div class=note>{inline(lines[0][2:])}</div>")
        lines = lines[1:]
    head = f"<h3>{inline(heading)}</h3>" if heading else ""
    # Other pages link to one post. The number changes when posts are reordered, so the address uses only the title
    anchor = html.escape(re.sub(r"\s+", "-", re.sub(r"^\d+\. ", "", heading).strip()))
    # GitHub fields take Markdown, not pasted formatting, so the source is kept for a second button
    source = html.escape("\n".join(lines).strip())
    # Same look for every copy button: the hint beside it says where that format fits best
    icon = ('<svg viewBox="0 0 16 16" width="14" height="14" aria-hidden="true"><rect x="5.5" y="5.5" width="8" height="8" rx="1.5" fill="none" stroke="currentColor" stroke-width="1.5"/>'
            '<path d="M10.5 3.5v-1a1 1 0 0 0-1-1h-6a1 1 0 0 0-1 1v6a1 1 0 0 0 1 1h1" fill="none" stroke="currentColor" stroke-width="1.5"/></svg>')
    def button(action, text):
        return f'<button onclick="{action}">{icon}<span>{text}</span></button>'
    attach = ""
    if attachments:
        # A page cannot put files on the clipboard, so it hands over the command that does
        command = "~/.claude/scripts/copy-files.sh " + " ".join(shlex.quote(str(p)) for p in attachments)
        names = "".join(f"<li>{html.escape(p.name)}</li>" for p in attachments)
        attach = (f'<div class=group><span class=label>② ファイル {len(attachments)} 個</span><div class=cell>'
                  f'<ul class=files>{names}</ul>'
                  f'<div class=line>{button("copyFiles(this)", "ファイルをコピー")}'
                  f'<span class=hint>本文を貼ったあとに押して、投稿先で貼り付ける</span></div>'
                  f'<textarea class=attach hidden>{html.escape(command)}</textarea>'
                  f'<textarea class=paths hidden>{html.escape(json.dumps([str(p) for p in attachments]))}</textarea></div></div>')
    # The numbers give the order: the command replaces the copied text, so the text has to be pasted first
    label = "① 本文" if attachments else "本文"
    # The notes say when and where to post, so they must not be skipped on the way to the buttons
    notes = f'<div class=notes>{"".join(notes)}</div>' if notes else ""
    return (f'<section class=card id="{anchor}">{head}{notes}'
            f'<div class=group><span class=label>{label}</span><div class=cell>'
            f'<div class=line>{button("copyPost(this)", "リッチテキストをコピー")}<span class=hint>おすすめ Slack、JIRA など</span></div>'
            f'<div class=line>{button("copyText(this, &#39;.source&#39;)", "Markdown をコピー")}<span class=hint>おすすめ GitHub など</span></div>'
            f'</div></div>{attach}'
            f'<textarea class=source hidden>{source}</textarea>'
            f'<div class=caption>コピーされる本文</div><div class=post>{render(lines, gap)}</div></section>')

lines = body.strip().split("\n")
# A "#" line inside a code block is a comment of that code, not a heading
in_code, fenced = set(), False
for n, l in enumerate(lines):
    if l.startswith("```"):
        fenced = not fenced
    elif fenced:
        in_code.add(n)
# Slack rewrites these on paste, so warn before the draft is copied
for n, l in enumerate(lines, 1):
    if re.match(r"^\*\*\d+\. ", l):
        print(f"warning line {n}: a bold line starting with a number becomes a numbered list in Slack (use ① or a word)", file=sys.stderr)
    if re.search(r"\d:\d{2}:\d", l):
        print(f"warning line {n}: a time with seconds like 17:18:19 turns :18: into an emoji in Slack (drop the seconds)", file=sys.stderr)
starts =[i for i, l in enumerate(lines)
          if i not in in_code and l.startswith("### ") and i + 1 < len(lines) and lines[i + 1].startswith("> ")]
if starts:
    parts = [render(lines[:starts[0]])]
    for n, s in enumerate(starts):
        end = starts[n + 1] if n + 1 < len(starts) else len(lines)
        # A level 1 or 2 heading ends the post and continues as plain page content
        stop = next((j for j in range(s + 1, end) if j not in in_code and re.match(r"^#{1,2}\s", lines[j])), end)
        parts.append(card(lines[s][4:], lines[s + 1:stop]))
        parts.append(render(lines[stop:end]))
    content = "".join(parts)
else:
    content = card("", lines, gap=False)

style = """body{font:15px/1.6 -apple-system,sans-serif;max-width:760px;margin:24px auto;padding:0 16px;color:#1c1f24;background:#fff}
table{border-collapse:collapse;margin:8px 0}th,td{border:1px solid #c8ccd2;padding:4px 10px;text-align:left}
th{background:#eef1f5}img{max-width:100%;border:1px solid #d9dee5}blockquote{margin:8px 0;padding-left:12px;border-left:3px solid #c8ccd2;color:#5b6470}
.card{border:1px solid #d9dee5;border-radius:8px;padding:12px 16px;margin:16px 0}.card h3{margin:0 0 6px}.card:target{border:2px solid #1d6fd6}
.notes{background:#fff8e1;border-left:3px solid #d99a00;border-radius:0 4px 4px 0;padding:6px 10px;margin-top:6px}.note{color:#3d3a2e;font-size:13px;overflow-wrap:anywhere}
.caption{margin-top:14px;font-size:12px;font-weight:600;color:#5b6470}.post{border:1px solid #d9dee5;border-radius:6px;background:#fafbfc;margin-top:4px;padding:8px 12px;overflow-wrap:anywhere}
button{font:inherit;display:inline-flex;align-items:center;justify-content:center;gap:6px;height:34px;padding:0 16px;box-sizing:border-box;border:1px solid #1d6fd6;background:#1d6fd6;color:#fff;border-radius:6px;cursor:pointer;white-space:nowrap}
button.copied{background:#2a7a3b;border-color:#2a7a3b}
.group{display:grid;grid-template-columns:112px minmax(0,1fr);column-gap:8px;margin-top:12px}
.label{font-size:13px;font-weight:600;line-height:34px}.cell{min-width:0}.line{display:flex;flex-wrap:wrap;align-items:center;gap:4px 10px;margin-bottom:6px}
.files{margin:0 0 6px;padding:0;list-style:none;font:12px/1.7 ui-monospace,monospace;color:#3d444d;overflow-wrap:anywhere}
.hint{color:#5b6470;font-size:13px}
pre{background:#f4f5f7;padding:8px 12px;overflow-x:auto}.post p{margin:0}"""
script = """
// The button itself says "copied", so nothing on the page moves and the answer is where the eyes already are
function restore(button) {
  button.querySelector('span').textContent = button.dataset.label;
  button.classList.remove('copied');
  button.style.minWidth = '';
}
function confirmCopy(button, message) {
  // Only the last pressed button says "copied", because the clipboard holds one thing at a time
  document.querySelectorAll('button.copied').forEach(restore);
  const text = button.querySelector('span');
  button.dataset.label = button.dataset.label || text.textContent;
  // Keep the width while the label is shorter, rounded up so the old label never wraps
  button.style.minWidth = Math.ceil(button.getBoundingClientRect().width) + 'px';
  text.textContent = message || 'コピーしました';
  button.classList.add('copied');
  clearTimeout(button.timer);
  button.timer = setTimeout(() => restore(button), 2000);
}
async function copyPost(button) {
  const post = button.closest('.card').querySelector('.post');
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
  confirmCopy(button);
}
async function copyText(button, field) {
  const source = button.closest('.card').querySelector(field);
  try {
    await navigator.clipboard.writeText(source.value);
  } catch (e) {
    // Same fallback as above: a hidden field cannot be selected, so show it for the copy
    source.hidden = false;
    source.select();
    document.execCommand('copy');
    source.hidden = true;
  }
  confirmCopy(button);
}
async function copyFiles(button) {
  const card = button.closest('.card');
  try {
    // Plain text keeps this a simple request, so the browser sends it without asking the server first
    const answer = await fetch(helper.url, {method: 'POST', headers: {'Content-Type': 'text/plain'},
      body: JSON.stringify({token: helper.token, files: JSON.parse(card.querySelector('.paths').value)})});
    if (!answer.ok) throw new Error(await answer.text());
    confirmCopy(button);
  } catch (e) {
    // The helper is not running (it stops after some idle hours), so hand over the command instead
    confirmCopy(button, 'コマンドをコピー (ターミナルで実行)');
    navigator.clipboard.writeText(card.querySelector('.attach').value).catch(() => {});
  }
}"""
# The secret keeps other web sites from asking the helper to copy files
token_file = pathlib.Path.home() / ".cache/md-to-html/token"
if not token_file.exists():
    token_file.parent.mkdir(parents=True, exist_ok=True)
    token_file.write_text(secrets.token_urlsafe(32))
    token_file.chmod(0o600)
script = "const helper = " + json.dumps({"url": "http://127.0.0.1:47615/", "token": token_file.read_text().strip()}) + ";" + script
page = (f'<!doctype html><html><head><meta charset="utf-8"><title>{html.escape(title)}</title>'
        f'<style>{style}</style></head><body><h1>{html.escape(title)}</h1>{content}<script>{script}</script></body></html>')
open(sys.argv[2], "w", encoding="utf-8").write(page)
PY
# The file button needs the helper, which stops by itself when idle
if grep -q 'class=paths' "$page" && ! curl -s -m 1 -o /dev/null http://127.0.0.1:47615/; then
  nohup python3 -I "$(dirname "$0")/copy-server.py" >/dev/null 2>&1 &
fi
# Reload the tab that already shows this page, so rebuilding a draft does not pile up tabs
"$(dirname "$0")/open-or-reload.sh" "$page"
echo "$page"
