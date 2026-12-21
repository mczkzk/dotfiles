#!/usr/bin/env python3
"""Build the task board page and the standup text from one board.json.

Usage: build.py [path/to/board.json]   (default: ~/work-board/board.json)
Writes index.html and standup.txt next to board.json and prints the standup text.
"""
import datetime
import html
import json
import os
import sys

path = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/work-board/board.json")
board = json.load(open(path, encoding="utf-8"))
out_dir = os.path.dirname(path)
standup = board["standup"]
today = datetime.date.today().isoformat()


def ticket_url(key):
    return standup["ticket_url"].format(key=key)


def todays_topics():
    """Items in the first column, plus items flagged "today", grouped by topic in board order."""
    first = board["columns"][0]["id"]
    topics = []
    for item in board["items"]:
        if not item.get("topic") or not (item["col"] == first or item.get("today")):
            continue
        urls = [ticket_url(k) for k in item.get("tickets", [])] + item.get("standup_urls", [])
        for topic in topics:
            if topic[0] == item["topic"]:
                topic[1] += [u for u in urls if u not in topic[1]]
                break
        else:
            topics.append([item["topic"], list(dict.fromkeys(urls))])
    return topics


def merge(old, new):
    """Keep what was already listed today, so work finished during the day stays in tomorrow's "yesterday"."""
    merged = [[t, list(u)] for t, u in old]
    for topic, urls in new:
        for kept in merged:
            if kept[0] == topic:
                kept[1] += [u for u in urls if u not in kept[1]]
                break
        else:
            merged.append([topic, list(urls)])
    return merged


last = standup.get("last") or {"date": today, "today": []}
if last["date"] != today:
    standup["prev"] = last["today"]
    last = {"date": today, "today": []}
last["today"] = merge(last["today"], todays_topics())
standup["last"] = last
if sum(max(len(urls), 1) for _, urls in last["today"]) > 5:
    print("warning: more than 5 entries under today; keep only what can move today", file=sys.stderr)


esc = html.escape
q = standup["questions"]
sections = [(q[0], standup.get("prev", [])), (q[1], last["today"]), (q[2], [])]


def plain(topics):
    return [line for topic, urls in topics for line in ["- " + topic] + ["  - " + u for u in urls]] or ["- " + standup["blocking"]]


def rich(topics):
    """Nested bullets, pasted into a chat tool as rich text: a topic, then its links one level down."""
    rows = "".join(
        f"<li>{esc(topic)}" + ("<ul>" + "".join(f'<li><a href="{esc(u)}">{esc(u)}</a></li>' for u in urls) + "</ul>" if urls else "") + "</li>"
        for topic, urls in topics
    )
    return f"<ul>{rows or '<li>' + esc(standup['blocking']) + '</li>'}</ul>"


text = "\n".join(line for question, topics in sections for line in [question] + plain(topics))
# A zero-width space after "1." keeps chat tools from turning the question into a numbered list that swallows the bullets below.
rich_html = "".join("<p>" + esc(question.replace(". ", ".\u200b ", 1)) + "</p>" + rich(topics) for question, topics in sections)


def item_html(item):
    parts = ["<li>"]
    if item.get("area"):
        parts.append(f'<span class="area">{esc(item["area"])}</span>')
    parts.append(f'<b>{esc(item["title"])}</b>')
    if item.get("body"):
        parts.append(f'<div>{item["body"]}</div>')  # body is trusted HTML written by the board owner
    keys = " ".join(f'<a href="{esc(ticket_url(k))}">{esc(k)}</a>' for k in item.get("tickets", []))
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
  .col, .standup {{ background: var(--card); border: 1px solid var(--line); border-radius: 10px; padding: 16px; }}
  .col.me {{ border: 2px solid var(--accent); }}
  .col h2 {{ font-size: 17px; margin: 0 0 6px; }}
  .count {{ display: inline-block; background: var(--line); border-radius: 6px; padding: 0 10px; font-weight: 700; font-size: 13px; }}
  .me .count {{ background: var(--accent); color: #fff; }}
  .col ul {{ list-style: none; margin: 12px 0 0; padding: 0; }}
  .col li {{ border-top: 1px solid var(--line); padding: 12px 0; overflow-wrap: anywhere; }}
  .area {{ display: block; color: var(--sub); font-size: 12px; }}
  .keys {{ font-size: 13px; }}
  .keys a {{ margin-right: 8px; white-space: nowrap; }}
  .standup {{ margin-bottom: 20px; }}
  .pages-title {{ font-size: 17px; margin: 28px 0 8px; }}
  .pages {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap: 8px 24px; background: var(--card); border: 1px solid var(--line); border-radius: 10px; padding: 8px 16px 16px; }}
  .pages h3 {{ font-size: 13px; color: var(--sub); margin: 8px 0 2px; }}
  .pages ul {{ margin: 0; padding-left: 18px; }}
  .standup summary {{ cursor: pointer; font-weight: 700; }}
  #standup {{ overflow-wrap: anywhere; font-size: 14px; margin: 12px 0; }}
  #standup p {{ margin: 6px 0 0; }}
  #standup ul {{ margin: 0; padding-left: 24px; }}
  button {{ font: inherit; padding: 6px 14px; border-radius: 8px; border: 1px solid var(--line); background: var(--ink); color: var(--card); cursor: pointer; min-height: 36px; }}
</style>
<main>
  <h1>{esc(board["title"])}</h1>
  <p class="lead">{esc(datetime.datetime.now().strftime("%Y-%m-%d %H:%M"))} 時点{" 。 " + board["note"] if board.get("note") else ""}</p>
  <details class="standup" open>
    <summary>スタンドアップ ({esc(today)})</summary>
    <div id="standup">{rich_html}</div>
    <button id="copy">リッチテキストをコピー</button>
  </details>
  <div class="board">{"".join(columns)}</div>
  {'<h2 class="pages-title">解説ページ</h2><div class="pages">' + pages + "</div>" if pages else ""}
</main>
<script>
  document.getElementById("copy").addEventListener("click", async (event) => {{
    const box = document.getElementById("standup");
    try {{
      await navigator.clipboard.write([new ClipboardItem({{
        "text/html": new Blob([box.innerHTML], {{ type: "text/html" }}),
        "text/plain": new Blob([box.innerText], {{ type: "text/plain" }}),
      }})]);
    }} catch {{
      // Clipboard access can be blocked inside a frame, so fall back to copying the selected block, which keeps the formatting.
      const range = document.createRange();
      range.selectNodeContents(box);
      getSelection().removeAllRanges();
      getSelection().addRange(range);
      document.execCommand("copy");
    }}
    event.target.textContent = "コピーしました";
  }});
</script>
"""

json.dump(board, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
open(os.path.join(out_dir, "index.html"), "w", encoding="utf-8").write(page)
open(os.path.join(out_dir, "standup.txt"), "w", encoding="utf-8").write(text + "\n")
print(text)
